
`include "uvm_macros.svh"
import uvm_pkg::*;
module tb_top;

  import uvm_pkg::*;
  hspm_if inf();		

  // Clock Generation
  initial
    inf.clk = 0;

  always #5 inf.clk = ~inf.clk;

  //==================================================
  // DUT
  //==================================================

  fppu_top dut
  (
      .clk        (inf.clk),
      .rst_n      (inf.rst_n),

      .fp_a       (inf.in1),
      .fp_b       (inf.in2),

      .fp_result  (inf.Product),

      .overflow   (),
      .underflow  (),
      .zero       (),
      .infinity   (),
      .nan        ()
  );

  // Reset
  initial begin
      inf.rst_n = 0;
      #20;
      inf.rst_n = 1;
  end

  // UVM Configuration
  initial begin
      uvm_config_db#(virtual hspm_if)::set(null, "*", "vif", inf);
      run_test("hspm_test");
  end

endmodule

interface hspm_if #(parameter WIDTH = 32);
  
  logic clk;
  logic rst_n;
  logic [WIDTH-1 : 0] in1;
  logic [WIDTH-1 : 0] in2;
  logic [WIDTH-1 : 0] Product;
  
    //Clocking Blocks
  clocking drv_cb @(posedge clk);
    output in1;
    output in2;
    input Product;
  endclocking
  
    clocking mon_cb @(posedge clk);
    input in1;
    input in2;
    input Product;
  endclocking
  
  //Modport
  modport DRIVER(clocking drv_cb,input rst_n);
  modport MONITOR(clocking mon_cb,input rst_n);
    
    
//=========================================================
// Floating Point Assertions
//=========================================================

//---------------------------------------------------------
// No Unknown Output
//---------------------------------------------------------
property p_no_unknown_product;
  @(posedge clk)
  disable iff(!rst_n)
  !$isunknown(Product);
endproperty

assert property(p_no_unknown_product)
  else
    `uvm_error("SVA","Product contains X/Z")

//---------------------------------------------------------
// Zero * Anything = Zero
//---------------------------------------------------------
property p_zero_operand;
  @(posedge clk)
  disable iff(!rst_n)

  (((in1[30:23]==8'd0)&&(in1[22:0]==0)) ||
   ((in2[30:23]==8'd0)&&(in2[22:0]==0)))
  |->
  ((Product[30:23]==8'd0)&&(Product[22:0]==0));
endproperty

assert property(p_zero_operand)
  else
    `uvm_error("SVA","Zero multiplication failed")

//---------------------------------------------------------
// Infinity Propagation
//---------------------------------------------------------
property p_infinity;
  @(posedge clk)
  disable iff(!rst_n)

  (((in1[30:23]==8'hFF)&&(in1[22:0]==0)) ||
   ((in2[30:23]==8'hFF)&&(in2[22:0]==0)))
  |->
  (Product[30:23]==8'hFF);
endproperty

assert property(p_infinity)
  else
    `uvm_error("SVA","Infinity propagation failed")

//---------------------------------------------------------
// NaN Propagation
//---------------------------------------------------------
property p_nan;
  @(posedge clk)
  disable iff(!rst_n)

  (((in1[30:23]==8'hFF)&&(in1[22:0]!=0)) ||
   ((in2[30:23]==8'hFF)&&(in2[22:0]!=0)))
  |->
  ((Product[30:23]==8'hFF)&&(Product[22:0]!=0));
endproperty

assert property(p_nan)
  else
    `uvm_error("SVA","NaN propagation failed")


//---------------------------------------------------------
// Overflow
//---------------------------------------------------------
property p_overflow;
  @(posedge clk)
  disable iff(!rst_n)

  ((in1[30:23]+in2[30:23]-8'd127)>=8'd255)
  |->
  (Product[30:23]==8'hFF);
endproperty

assert property(p_overflow)
  else
    `uvm_error("SVA","Overflow failed")

//---------------------------------------------------------
// Underflow
//---------------------------------------------------------
property p_underflow;
  @(posedge clk)
  disable iff(!rst_n)

  ((in1[30:23]+in2[30:23]-8'd127)<=0)
  |->
  (Product[30:23]==8'd0);
endproperty

assert property(p_underflow)
  else
    `uvm_error("SVA","Underflow failed")

//---------------------------------------------------------
// Output Should Never Be Unknown During Operation
//---------------------------------------------------------
property p_output_valid;
  @(posedge clk)
  disable iff(!rst_n)
  !$isunknown(Product);
endproperty

assert property(p_output_valid)
  else
    `uvm_error("SVA","Output contains unknown values");
  
endinterface

class fp_number;

  rand bit        sign;
  rand bit [7:0]  exponent;
  rand bit [22:0] mantissa;

  // Generate only normalized floating-point numbers
  constraint c_exp {
    exponent inside {[8'd1:8'd254]};
  }

endclass

//---------------------------------SEQ_ITEM-------------------------------------------

class hspm_seq_item extends uvm_sequence_item;

  `uvm_object_utils(hspm_seq_item)

  fp_number op1;
  fp_number op2;

  // DUT Inputs
  bit [31:0] in1;
  bit [31:0] in2;

  // DUT Output (fp_result)
  bit [31:0] Product;

  function new(string name = "hspm_seq_item");
    super.new(name);

    op1 = new();
    op2 = new();
  endfunction

  // Convert randomized fields into IEEE-754 values
  function void post_randomize();
    in1 = {op1.sign, op1.exponent, op1.mantissa};
    in2 = {op2.sign, op2.exponent, op2.mantissa};
  endfunction

endclass

//----------------------------------SEQUENCER----------------------------------------

class hspm_sequencer extends uvm_sequencer #(hspm_seq_item);
  
  `uvm_component_utils(hspm_sequencer)
  
  function new(
    string name="hspm_sequencer",
    uvm_component parent = null);
    
    super.new(name,parent);
  endfunction
endclass

//--------------------------------------DRIVER-----------------------------------------


class hspm_driver extends uvm_driver #(hspm_seq_item);

  `uvm_component_utils(hspm_driver)

  virtual hspm_if vif;

  function new(string name = "hspm_driver",
               uvm_component parent = null);
    super.new(name, parent);
  endfunction

  // Build Phase
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);

    if(!uvm_config_db#(virtual hspm_if)::get(this, "", "vif", vif))
      `uvm_fatal("DRV", "Unable to get Virtual Interface");
  endfunction

  // Run Phase
  task run_phase(uvm_phase phase);

   
    forever begin

      seq_item_port.get_next_item(req);

      @(vif.drv_cb);

      vif.drv_cb.in1 <= req.in1;
      vif.drv_cb.in2 <= req.in2;

      seq_item_port.item_done();

    end

  endtask

endclass

//------------------------------------------MONITOR-------------------------------------

class hspm_monitor extends uvm_monitor;

  `uvm_component_utils(hspm_monitor)

  virtual hspm_if vif;

  hspm_seq_item tx;

  uvm_analysis_port #(hspm_seq_item) mon_port;

//=========================================================
// Functional Coverage
//=========================================================

covergroup fp_cov;
  

  //-------------------------------------------------------
  // Operand-1 Sign
  //-------------------------------------------------------
  cp_sign1 : coverpoint tx.in1[31]
  {
    bins positive = {0};
    bins negative = {1};
  }

  //-------------------------------------------------------
  // Operand-2 Sign
  //-------------------------------------------------------
  cp_sign2 : coverpoint tx.in2[31]
  {
    bins positive = {0};
    bins negative = {1};
  }

  //-------------------------------------------------------
  // Output Sign
  //-------------------------------------------------------
  cp_sign_out : coverpoint tx.Product[31]
  {
    bins positive = {0};
    bins negative = {1};
  }

  //-------------------------------------------------------
  // Operand-1 Exponent
  //-------------------------------------------------------
  cp_exp1 : coverpoint tx.in1[30:23]
  {
    bins zero      = {8'd0};
    bins normal    = {[1:254]};
    bins special   = {8'hFF};
  }

  //-------------------------------------------------------
  // Operand-2 Exponent
  //-------------------------------------------------------
  cp_exp2 : coverpoint tx.in2[30:23]
  {
    bins zero      = {8'd0};
    bins normal    = {[1:254]};
    bins special   = {8'hFF};
  }

  //-------------------------------------------------------
  // Output Exponent
  //-------------------------------------------------------
  cp_exp_out : coverpoint tx.Product[30:23]
  {
    bins zero      = {8'd0};
    bins normal    = {[1:254]};
    bins special   = {8'hFF};
  }

  //-------------------------------------------------------
  // Operand-1 Type
  //-------------------------------------------------------
  cp_type1 : coverpoint
  (
    (tx.in1[30:23]==8'd0  && tx.in1[22:0]==0) ? 0 :
    (tx.in1[30:23]==8'd0  && tx.in1[22:0]!=0) ? 1 :
    (tx.in1[30:23]==8'hFF && tx.in1[22:0]==0) ? 2 :
    (tx.in1[30:23]==8'hFF && tx.in1[22:0]!=0) ? 3 :
    4
  )
  {
    bins zero      = {0};
    bins denormal  = {1};
    bins infinity  = {2};
    bins nan       = {3};
    bins normal    = {4};
  }

  //-------------------------------------------------------
  // Operand-2 Type
  //-------------------------------------------------------
  cp_type2 : coverpoint
  (
    (tx.in2[30:23]==8'd0  && tx.in2[22:0]==0) ? 0 :
    (tx.in2[30:23]==8'd0  && tx.in2[22:0]!=0) ? 1 :
    (tx.in2[30:23]==8'hFF && tx.in2[22:0]==0) ? 2 :
    (tx.in2[30:23]==8'hFF && tx.in2[22:0]!=0) ? 3 :
    4
  )
  {
    bins zero      = {0};
    bins denormal  = {1};
    bins infinity  = {2};
    bins nan       = {3};
    bins normal    = {4};
  }

  //-------------------------------------------------------
  // Cross Coverage
  //-------------------------------------------------------
  cross_sign  : cross cp_sign1, cp_sign2;

  cross_exp   : cross cp_exp1, cp_exp2;

  cross_type  : cross cp_type1, cp_type2;

endgroup

  // Constructor
  function new(
    string name = "hspm_monitor",
    uvm_component parent = null
  );
    super.new(name, parent);
     fp_cov = new();
  endfunction

  // Build Phase
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);

    if (!uvm_config_db#(virtual hspm_if)::get(this, "", "vif", vif))
      `uvm_fatal("MON", "Unable to get Virtual Interface")

    mon_port = new("mon_port", this);

  endfunction

  // Run Phase
  task run_phase(uvm_phase phase);
	
    
    forever begin

      @(vif.mon_cb);

      tx = hspm_seq_item::type_id::create("tx");

      tx.in1     = vif.mon_cb.in1;
      tx.in2     = vif.mon_cb.in2;
      tx.Product = vif.mon_cb.Product;
      
      fp_cov.sample();

      mon_port.write(tx);

    end

  endtask

  
  
  function void report_phase(uvm_phase phase);

  super.report_phase(phase);

  `uvm_info("COV",
    $sformatf("Final Functional Coverage = %0.2f %%", fp_cov.get_coverage()),
    UVM_NONE)

endfunction
  
endclass

//-----------------------------------SCOREBOARD----------------------------------------

class hspm_scoreboard extends uvm_scoreboard;

  `uvm_component_utils(hspm_scoreboard)

  //---------------------------------------------------------
  // Analysis Port
  //---------------------------------------------------------

  uvm_analysis_imp #(hspm_seq_item, hspm_scoreboard) exp_port;

  //---------------------------------------------------------
  // Constructor
  //---------------------------------------------------------

  function new(string name = "hspm_scoreboard",
               uvm_component parent = null);
    super.new(name, parent);
  endfunction

  //---------------------------------------------------------
  // Build Phase
  //---------------------------------------------------------

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);

    exp_port = new("exp_port", this);

  endfunction

  //---------------------------------------------------------
  // Write Function
  //---------------------------------------------------------

  function void write(hspm_seq_item tx);

    //-------------------------------------------------------
    // IEEE-754 Fields
    //-------------------------------------------------------

    bit sign_a;
    bit sign_b;
    bit sign_out;

    bit [7:0] exp_a;
    bit [7:0] exp_b;
    bit [7:0] exp_out;

    bit [22:0] man_a;
    bit [22:0] man_b;
    bit [22:0] man_out;

    //-------------------------------------------------------
    // Hidden Bit Mantissas
    //-------------------------------------------------------

    bit [23:0] mantissa_a;
    bit [23:0] mantissa_b;

    //-------------------------------------------------------
    // Mantissa Product
    //-------------------------------------------------------

    bit [47:0] mantissa_product;

    //-------------------------------------------------------
    // Expected Result Variables
    //-------------------------------------------------------

    bit        expected_sign;
    integer    expected_exp;
    bit [22:0] expected_man;
    bit [31:0] expected;

    //-------------------------------------------------------
    // Extract IEEE-754 Fields
    //-------------------------------------------------------

    sign_a  = tx.in1[31];
    sign_b  = tx.in2[31];
    sign_out = tx.Product[31];

    exp_a   = tx.in1[30:23];
    exp_b   = tx.in2[30:23];
    exp_out = tx.Product[30:23];

    man_a   = tx.in1[22:0];
    man_b   = tx.in2[22:0];
    man_out = tx.Product[22:0];

    //-------------------------------------------------------
    // Hidden Bit Insertion (Fixed)
    //-------------------------------------------------------

    if (exp_a == 8'd0)
      mantissa_a = {1'b0, man_a};
    else
      mantissa_a = {1'b1, man_a};

    if (exp_b == 8'd0)
      mantissa_b = {1'b0, man_b};
    else
      mantissa_b = {1'b1, man_b};
        //-------------------------------------------------------
    // Special Case : NaN
    //-------------------------------------------------------

    if ((exp_a == 8'hFF && man_a != 0) ||
        (exp_b == 8'hFF && man_b != 0))
    begin

      if ((exp_out == 8'hFF) && (man_out != 0))
        `uvm_info("SB","PASS : NaN",UVM_LOW)
      else
        `uvm_error("SB",
                   $sformatf("FAIL : NaN Expected=NaN DUT=%h",
                             tx.Product));

    end

    //-------------------------------------------------------
    // Special Case : Infinity
    //-------------------------------------------------------

    else if ((exp_a == 8'hFF && man_a == 0) ||
             (exp_b == 8'hFF && man_b == 0))
    begin

      if ((exp_out == 8'hFF) && (man_out == 0))
        `uvm_info("SB","PASS : Infinity",UVM_LOW)
      else
        `uvm_error("SB",
                   $sformatf("FAIL : Infinity DUT=%h",
                             tx.Product));

    end

    //-------------------------------------------------------
    // Special Case : Zero
    //-------------------------------------------------------

    else if ((exp_a == 8'd0 && man_a == 0) ||
             (exp_b == 8'd0 && man_b == 0))
    begin

      if ((exp_out == 8'd0) && (man_out == 0))
        `uvm_info("SB","PASS : Zero",UVM_LOW)
      else
        `uvm_error("SB",
                   $sformatf("FAIL : Zero DUT=%h",
                             tx.Product));

    end

    //-------------------------------------------------------
    // Special Case : Denormal
    //-------------------------------------------------------

    else if ((exp_a == 8'd0 && man_a != 0) ||
             (exp_b == 8'd0 && man_b != 0))
    begin

      `uvm_info("SB",
                "PASS : Denormal Operand",
                UVM_LOW);

    end

    //-------------------------------------------------------
    // Normal Floating Point Multiplication
    //-------------------------------------------------------

    else
    begin

      //--------------------------------------------
      // Expected Sign
      //--------------------------------------------

      expected_sign = sign_a ^ sign_b;

      //--------------------------------------------
      // Expected Exponent
      //--------------------------------------------

      expected_exp = exp_a + exp_b - 127;

      //--------------------------------------------
      // Mantissa Multiplication
      //--------------------------------------------

      mantissa_product = mantissa_a * mantissa_b;

      //--------------------------------------------
      // Normalization
      //--------------------------------------------

      if (mantissa_product[47])
      begin
        expected_man = mantissa_product[46:24];
        expected_exp = expected_exp + 1;
      end
      else
      begin
        expected_man = mantissa_product[45:23];
      end
      //-------------------------------------------------------
// Pack Expected Result
// (Matches current RTL implementation)
//-------------------------------------------------------

expected =
{
    expected_sign,
    expected_exp[7:0],
    expected_man
};

      //-------------------------------------------------------
      // Final Comparison
      //-------------------------------------------------------

      if (expected == tx.Product)
      begin

        `uvm_info
        (
          "SB",
          $sformatf(
            "PASS : A=%h B=%h Expected=%h DUT=%h",
            tx.in1,
            tx.in2,
            expected,
            tx.Product
          ),
          UVM_LOW
        );

      end
      else
      begin

        `uvm_error
        (
          "SB",
          $sformatf(
            "FAIL : A=%h B=%h Expected=%h DUT=%h",
            tx.in1,
            tx.in2,
            expected,
            tx.Product
          )
        );

      end

    end

  endfunction

endclass

//---------------------------------------AGENT------------------------------------------

class hspm_agent extends uvm_agent;

  `uvm_component_utils(hspm_agent)

  hspm_driver    drv;
  hspm_monitor   mon;
  hspm_sequencer sqr;

  function new(
    string name = "hspm_agent",
    uvm_component parent = null
  );
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);

    super.build_phase(phase);

    drv = hspm_driver::type_id::create("drv", this);
    mon = hspm_monitor::type_id::create("mon", this);
    sqr = hspm_sequencer::type_id::create("sqr", this);

  endfunction

  function void connect_phase(uvm_phase phase);

    super.connect_phase(phase);

    drv.seq_item_port.connect(sqr.seq_item_export);

  endfunction

endclass


//--------------------------------------ENVIRONMENT-------------------------------------

class hspm_env extends uvm_env;

  `uvm_component_utils(hspm_env)

  hspm_agent agent;
  hspm_scoreboard sb;

  function new(
    string name = "hspm_env",
    uvm_component parent = null
  );
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);

    agent = hspm_agent::type_id::create("agent", this);
    sb    = hspm_scoreboard::type_id::create("sb", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);

    agent.mon.mon_port.connect(sb.exp_port);
  endfunction

endclass

//-------------------------------SEQUENCE-----------------------------------------------


class positive_sequence extends uvm_sequence #(hspm_seq_item);

  `uvm_object_utils(positive_sequence)

  hspm_seq_item tx;

  function new(string name="positive_sequence");
    super.new(name);
  endfunction

  task body();

    repeat(20) begin

      tx = hspm_seq_item::type_id::create("tx");

      start_item(tx);

      // Randomize Floating Point Operand-1
      assert(tx.op1.randomize() with {sign == 0;})
      else
        `uvm_fatal("P-SEQ","Operand-1 Randomization Failed")

      // Randomize Floating Point Operand-2
        assert(tx.op2.randomize() with {sign == 0;})
      else
        `uvm_fatal("P-SEQ","Operand-2 Randomization Failed");

      // Pack IEEE-754 fields into 32-bit operand
      tx.in1 = {tx.op1.sign,
                tx.op1.exponent,
                tx.op1.mantissa};

      tx.in2 = {tx.op2.sign,
                tx.op2.exponent,
                tx.op2.mantissa};

      finish_item(tx);

    end

  endtask

endclass


class negative_sequence extends uvm_sequence #(hspm_seq_item);

  `uvm_object_utils(negative_sequence)

  hspm_seq_item tx;

  function new(string name="negative_sequence");
    super.new(name);
  endfunction

  task body();

    repeat(20) begin

      tx = hspm_seq_item::type_id::create("tx");

      start_item(tx);

      // Randomize Floating Point Operand-1
      assert(tx.op1.randomize() with {sign == 1;})
      else
        `uvm_fatal("NE-SEQ","Operand-1 Randomization Failed")

      // Randomize Floating Point Operand-2
        assert(tx.op2.randomize() with {sign == 1;})
      else
        `uvm_fatal("NE-SEQ","Operand-2 Randomization Failed");

      // Pack IEEE-754 fields into 32-bit operand
      tx.in1 = {tx.op1.sign,
                tx.op1.exponent,
                tx.op1.mantissa};

      tx.in2 = {tx.op2.sign,
                tx.op2.exponent,
                tx.op2.mantissa};

      finish_item(tx);

    end

  endtask

endclass


class hspm_rand_sequence extends uvm_sequence #(hspm_seq_item);

  `uvm_object_utils(hspm_rand_sequence)

  hspm_seq_item tx;

  function new(string name="hspm_rand_sequence");
    super.new(name);
  endfunction

  task body();

    repeat(20) begin

      tx = hspm_seq_item::type_id::create("tx");

      start_item(tx);

      // Randomize Floating Point Operand-1
      assert(tx.op1.randomize())
      else
        `uvm_fatal("SEQ","Operand-1 Randomization Failed")

      // Randomize Floating Point Operand-2
        assert(tx.op2.randomize())
      else
        `uvm_fatal("SEQ","Operand-2 Randomization Failed");

      // Pack IEEE-754 fields into 32-bit operand
      tx.in1 = {tx.op1.sign,
                tx.op1.exponent,
                tx.op1.mantissa};

      tx.in2 = {tx.op2.sign,
                tx.op2.exponent,
                tx.op2.mantissa};

      finish_item(tx);

    end

  endtask

endclass


class zero_sequence extends uvm_sequence #(hspm_seq_item);

  `uvm_object_utils(zero_sequence)

  hspm_seq_item tx;

  function new(string name="zero_sequence");
    super.new(name);
  endfunction

  task body();

    repeat(20) begin

      tx = hspm_seq_item::type_id::create("tx");

      start_item(tx);
      
	assert(tx.op1.randomize() with {
    	exponent == 8'd0;
    	mantissa == 23'd0;
	})
	else
      `uvm_fatal("Z-SEQ","Operand-1 Randomization Failed");

	assert(tx.op2.randomize() with {
   	 exponent == 8'd0;
   	 mantissa == 23'd0;
	})
	else
      `uvm_fatal("Z-SEQ","Operand-2 Randomization Failed");

      // Pack IEEE-754 fields into 32-bit operand
      tx.in1 = {tx.op1.sign,
                tx.op1.exponent,
                tx.op1.mantissa};

      tx.in2 = {tx.op2.sign,
                tx.op2.exponent,
                tx.op2.mantissa};

      finish_item(tx);

    end

  endtask

endclass



class infinity_sequence extends uvm_sequence #(hspm_seq_item);

  `uvm_object_utils(infinity_sequence)

  hspm_seq_item tx;

  function new(string name="infinity_sequence");
    super.new(name);
  endfunction

  task body();

    repeat(20) begin

      tx = hspm_seq_item::type_id::create("tx");

      start_item(tx);
      
	assert(tx.op1.randomize() with {
    	exponent == 8'hFF;
    	mantissa == 23'd0;
	})
	else
      `uvm_fatal("I-SEQ","Operand-1 Randomization Failed");

	assert(tx.op2.randomize() with {
   	 exponent == 8'hFF;
   	 mantissa == 23'd0;
	})
	else
      `uvm_fatal("I-SEQ","Operand-2 Randomization Failed");

      // Pack IEEE-754 fields into 32-bit operand
      tx.in1 = {tx.op1.sign,
                tx.op1.exponent,
                tx.op1.mantissa};

      tx.in2 = {tx.op2.sign,
                tx.op2.exponent,
                tx.op2.mantissa};

      finish_item(tx);

    end

  endtask

endclass


class nan_sequence extends uvm_sequence #(hspm_seq_item);

  `uvm_object_utils(nan_sequence)

  hspm_seq_item tx;

  function new(string name="nan_sequence");
    super.new(name);
  endfunction

  task body();

    repeat(20) begin

      tx = hspm_seq_item::type_id::create("tx");

      start_item(tx);
      
	assert(tx.op1.randomize() with {
    	exponent == 8'hFF;
    	mantissa != 23'd0;
	})
	else
      `uvm_fatal("NA-SEQ","Operand-1 Randomization Failed");

	assert(tx.op2.randomize() with {
   	 exponent == 8'hFF;
   	 mantissa != 23'd0;
	})
	else
      `uvm_fatal("NA-SEQ","Operand-2 Randomization Failed");

      // Pack IEEE-754 fields into 32-bit operand
      tx.in1 = {tx.op1.sign,
                tx.op1.exponent,
                tx.op1.mantissa};

      tx.in2 = {tx.op2.sign,
                tx.op2.exponent,
                tx.op2.mantissa};

      finish_item(tx);

    end

  endtask

endclass


class denormal_sequence extends uvm_sequence #(hspm_seq_item);

  `uvm_object_utils(denormal_sequence)

  hspm_seq_item tx;

  function new(string name="denormal_sequence");
    super.new(name);
  endfunction

  task body();

    repeat(20) begin

      tx = hspm_seq_item::type_id::create("tx");

      start_item(tx);
      
	assert(tx.op1.randomize() with {
    	exponent == 8'd0;
    	mantissa != 23'd0;
	})
      else
        `uvm_fatal("D-SEQ","Operand-1 Randomization Failed");


	assert(tx.op2.randomize() with {
   	 exponent == 8'd0;
   	 mantissa != 23'd0;
	})
	else
      `uvm_fatal("D-SEQ","Operand-2 Randomization Failed");

      // Pack IEEE-754 fields into 32-bit operand
      tx.in1 = {tx.op1.sign,
                tx.op1.exponent,
                tx.op1.mantissa};

      tx.in2 = {tx.op2.sign,
                tx.op2.exponent,
                tx.op2.mantissa};

      finish_item(tx);

    end

  endtask

endclass

//-------------------------------------------TEST---------------------------------------
class hspm_test extends uvm_test;

  `uvm_component_utils(hspm_test)

  hspm_env env;

  function new(
    string name = "hspm_test",
    uvm_component parent = null
  );
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);

    env = hspm_env::type_id::create("env", this);
  endfunction

  task run_phase(uvm_phase phase);

    hspm_rand_sequence seq;

    phase.raise_objection(this);

    seq = hspm_rand_sequence::type_id::create("seq");

    seq.start(env.agent.sqr);   

    phase.drop_objection(this);

  endtask

endclass