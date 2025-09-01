// UVM-based ImageConv Testbench
// =============================================================================

`include "uvm_macros.svh"
import uvm_pkg::*;

// =============================================================================
// Transaction Class
// =============================================================================
class imageconv_transaction extends uvm_sequence_item;
    // Input fields
    rand bit [71:0] i_f;        // Filter coefficients
    rand bit [7:0]  i_x;        // Input pixel
    rand bit        i_valid;
    rand bit        i_ready;
    
    // Output fields
    bit [7:0]  o_y;             // Output pixel
    bit        o_valid;
    bit        o_ready;
    
    // Metadata
    int pixel_id;
    string operation;
    
    `uvm_object_utils_begin(imageconv_transaction)
        `uvm_field_int(i_f, UVM_ALL_ON)
        `uvm_field_int(i_x, UVM_ALL_ON)
        `uvm_field_int(i_valid, UVM_ALL_ON)
        `uvm_field_int(i_ready, UVM_ALL_ON)
        `uvm_field_int(o_y, UVM_ALL_ON)
        `uvm_field_int(o_valid, UVM_ALL_ON)
        `uvm_field_int(o_ready, UVM_ALL_ON)
        `uvm_field_int(pixel_id, UVM_ALL_ON)
        `uvm_field_string(operation, UVM_ALL_ON)
    `uvm_object_utils_end
    
    function new(string name = "imageconv_transaction");
        super.new(name);
    endfunction
    
    // Constraint for realistic scenarios
    constraint c_valid { i_valid dist {1 := 80, 0 := 20}; }
    constraint c_ready { i_ready dist {1 := 90, 0 := 10}; }
endclass

// =============================================================================
// Sequencer
// =============================================================================
typedef uvm_sequencer#(imageconv_transaction) imageconv_sequencer;

// =============================================================================
// Driver
// =============================================================================
class imageconv_driver extends uvm_driver#(imageconv_transaction);
    `uvm_component_utils(imageconv_driver)
    
    virtual imageconv_interface vif;
    
    function new(string name = "imageconv_driver", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    
    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual imageconv_interface)::get(this, "", "vif", vif))
            `uvm_fatal("NOVIF", "Virtual interface must be set for driver!")
    endfunction
    
    virtual task run_phase(uvm_phase phase);
        imageconv_transaction req;
        
        // Initialize signals
        vif.i_f <= 72'h0;
        vif.i_x <= 8'h0;
        vif.i_valid <= 1'b0;
        vif.i_ready <= 1'b1;
        
        forever begin
            seq_item_port.get_next_item(req);
            drive_transaction(req);
            seq_item_port.item_done();
        end
    endtask
    
    virtual task drive_transaction(imageconv_transaction req);
        @(posedge vif.clk);
        
        vif.i_f <= req.i_f;
        vif.i_x <= req.i_x;
        vif.i_valid <= req.i_valid;
        vif.i_ready <= req.i_ready;
        
        // Wait for handshake if valid
        if (req.i_valid) begin
            while (!vif.o_ready && req.i_valid) begin
                @(posedge vif.clk);
            end
        end
    endtask
endclass

// =============================================================================
// Monitor
// =============================================================================
class imageconv_monitor extends uvm_monitor;
    `uvm_component_utils(imageconv_monitor)
    
    virtual imageconv_interface vif;
    uvm_analysis_port#(imageconv_transaction) ap;
    
    function new(string name = "imageconv_monitor", uvm_component parent = null);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction
    
    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual imageconv_interface)::get(this, "", "vif", vif))
            `uvm_fatal("NOVIF", "Virtual interface must be set for monitor!")
    endfunction
    
    virtual task run_phase(uvm_phase phase);
        imageconv_transaction tr;
        
        forever begin
            @(posedge vif.clk);
            if (vif.i_valid && vif.o_ready) begin
                tr = imageconv_transaction::type_id::create("tr");
                tr.i_f = vif.i_f;
                tr.i_x = vif.i_x;
                tr.i_valid = vif.i_valid;
                tr.i_ready = vif.i_ready;
                tr.o_y = vif.o_y;
                tr.o_valid = vif.o_valid;
                tr.o_ready = vif.o_ready;
                ap.write(tr);
            end
        end
    endtask
endclass

// =============================================================================
// Agent
// =============================================================================
class imageconv_agent extends uvm_agent;
    `uvm_component_utils(imageconv_agent)
    
    imageconv_sequencer sqr;
    imageconv_driver    drv;
    imageconv_monitor   mon;
    
    function new(string name = "imageconv_agent", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    
    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        
        sqr = imageconv_sequencer::type_id::create("sqr", this);
        drv = imageconv_driver::type_id::create("drv", this);
        mon = imageconv_monitor::type_id::create("mon", this);
    endfunction
    
    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        drv.seq_item_port.connect(sqr.seq_item_export);
    endfunction
endclass

// =============================================================================
// Scoreboard
// =============================================================================
class imageconv_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(imageconv_scoreboard)
    
    uvm_analysis_imp#(imageconv_transaction, imageconv_scoreboard) ap_imp;
    
    // Golden model data
    int golden_file;
    int result_file;
    int diff_file;
    int pixel_count;
    bit [7:0] golden_pixel;
    bit test_passed;
    int mismatches;
    
    // Test configuration
    string golden_result_path;
    string project_dir;
    int image_width;
    int image_height;
    
    function new(string name = "imageconv_scoreboard", uvm_component parent = null);
        super.new(name, parent);
        ap_imp = new("ap_imp", this);
        pixel_count = 0;
        test_passed = 1;
        mismatches = 0;
    endfunction
    
    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        
        // Get configuration from test
        if (!uvm_config_db#(string)::get(this, "", "golden_result_path", golden_result_path))
            `uvm_fatal("NO_GOLDEN", "Golden result path must be set!")
        
        if (!uvm_config_db#(string)::get(this, "", "project_dir", project_dir))
            `uvm_fatal("NO_PROJ_DIR", "Project directory must be set!")
            
        if (!uvm_config_db#(int)::get(this, "", "image_width", image_width))
            `uvm_fatal("NO_WIDTH", "Image width must be set!")
            
        if (!uvm_config_db#(int)::get(this, "", "image_height", image_height))
            `uvm_fatal("NO_HEIGHT", "Image height must be set!")
    endfunction
    
    virtual function void start_of_simulation_phase(uvm_phase phase);
        string line;
        int temp;
        
        // Open golden result file
        golden_file = $fopen(golden_result_path, "r");
        if (golden_file == 0) begin
            `uvm_fatal("FILE_OPEN", $sformatf("Cannot open golden result file: %s", golden_result_path))
        end
        
        // Skip PGM header
        temp = $fgets(line, golden_file);
        temp = $fgets(line, golden_file);
        temp = $fgets(line, golden_file);
        temp = $fgets(line, golden_file);
        
        // Open output files
        result_file = $fopen({project_dir, "/uvm_result.pgm"}, "w");
        diff_file = $fopen({project_dir, "/uvm_diff.pgm"}, "w");
        
        // Write PGM headers
        $fwrite(result_file, "P2\n# UVM Generated Result\n%d %d\n255\n", image_width, image_height);
        $fwrite(diff_file, "P2\n# UVM Generated Difference\n%d %d\n255\n", image_width, image_height);
    endfunction
    
    virtual function void write(imageconv_transaction t);
        int temp;
        bit [7:0] diff;
        
        if (t.o_valid && t.i_ready) begin
            // Read golden pixel
            temp = $fscanf(golden_file, "%d ", golden_pixel);
            
            // Calculate difference
            diff = (t.o_y > golden_pixel) ? (t.o_y - golden_pixel) : (golden_pixel - t.o_y);
            
            // Write to output files
            $fwrite(result_file, "%d ", t.o_y);
            $fwrite(diff_file, "%d ", diff);
            
            if ((pixel_count % image_width) == (image_width - 1)) begin
                $fwrite(result_file, "\n");
                $fwrite(diff_file, "\n");
            end
            
            // Check match
            if (golden_pixel == t.o_y) begin
                `uvm_info("PIXEL_MATCH", $sformatf("Pixel %0d: Expected=%0d, Got=%0d - MATCH", 
                         pixel_count, golden_pixel, t.o_y), UVM_HIGH)
            end else begin
                `uvm_error("PIXEL_MISMATCH", $sformatf("Pixel %0d: Expected=%0d, Got=%0d - MISMATCH", 
                          pixel_count, golden_pixel, t.o_y))
                test_passed = 0;
                mismatches++;
            end
            
            pixel_count++;
        end
    endfunction
    
    virtual function void final_phase(uvm_phase phase);
        $fclose(golden_file);
        $fclose(result_file);
        $fclose(diff_file);
        
        if (test_passed) begin
            `uvm_info("TEST_RESULT", "TEST PASSED! ALL PIXELS MATCH GOLDEN RESULT!", UVM_LOW)
        end else begin
            `uvm_error("TEST_RESULT", $sformatf("TEST FAILED! %0d PIXEL MISMATCHES OUT OF %0d", 
                      mismatches, pixel_count))
        end
    endfunction
endclass

// =============================================================================
// Environment
// =============================================================================
class imageconv_env extends uvm_env;
    `uvm_component_utils(imageconv_env)
    
    imageconv_agent agent;
    imageconv_scoreboard sb;
    
    function new(string name = "imageconv_env", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    
    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agent = imageconv_agent::type_id::create("agent", this);
        sb = imageconv_scoreboard::type_id::create("sb", this);
    endfunction
    
    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agent.mon.ap.connect(sb.ap_imp);
    endfunction
endclass

// =============================================================================
// Image Processing Sequence
// =============================================================================
class imageconv_image_sequence extends uvm_sequence#(imageconv_transaction);
    `uvm_object_utils(imageconv_image_sequence)
    
    // Test parameters
    string test_image_path;
    bit [71:0] filter_coeffs;
    string project_dir;
    int image_width, image_height;
    int padding_size;
    
    function new(string name = "imageconv_image_sequence");
        super.new(name);
        padding_size = 1; // For 3x3 filter
    endfunction
    
    virtual task body();
        imageconv_transaction req;
        int test_image_file;
        string line;
        int temp, pixel_val, pixel_id;
        
        // Open test image
        test_image_file = $fopen(test_image_path, "r");
        if (test_image_file == 0) begin
            `uvm_fatal("FILE_OPEN", $sformatf("Cannot open test image: %s", test_image_path))
        end
        
        // Read PGM header
        temp = $fgets(line, test_image_file);
        temp = $fgets(line, test_image_file);
        temp = $fscanf(test_image_file, "%d %d\n", image_width, image_height);
        temp = $fgets(line, test_image_file);
        
        `uvm_info("IMG_INFO", $sformatf("Processing image: %dx%d", image_width, image_height), UVM_LOW)
        
        // Send reset sequence
        req = imageconv_transaction::type_id::create("reset_req");
        req.i_valid = 0;
        req.i_ready = 1;
        req.i_f = filter_coeffs;
        start_item(req);
        finish_item(req);
        
        // Send top padding row
        for (int i = 0; i < (image_width + 2*padding_size); i++) begin
            req = imageconv_transaction::type_id::create("padding_req");
            req.i_x = 0;
            req.i_valid = 1;
            req.i_ready = 1;
            req.i_f = filter_coeffs;
            req.pixel_id = -(image_width + 2*padding_size) + i;
            req.operation = "top_padding";
            start_item(req);
            finish_item(req);
        end
        
        // Send image data with side padding
        for (int row = 0; row < image_height; row++) begin
            for (int col = 0; col < (image_width + 2*padding_size); col++) begin
                req = imageconv_transaction::type_id::create("image_req");
                
                if (col == 0 || col == (image_width + 2*padding_size - 1)) begin
                    // Side padding
                    req.i_x = 0;
                    req.operation = "side_padding";
                end else begin
                    // Actual image data
                    temp = $fscanf(test_image_file, "%d ", pixel_val);
                    req.i_x = pixel_val;
                    req.operation = "image_data";
                end
                
                req.i_valid = 1;
                req.i_ready = 1;
                req.i_f = filter_coeffs;
                req.pixel_id = row * (image_width + 2*padding_size) + col;
                
                start_item(req);
                finish_item(req);
            end
        end
        
        // Send bottom padding row
        for (int i = 0; i < (image_width + 2*padding_size); i++) begin
            req = imageconv_transaction::type_id::create("padding_req");
            req.i_x = 0;
            req.i_valid = 1;
            req.i_ready = 1;
            req.i_f = filter_coeffs;
            req.pixel_id = image_height * (image_width + 2*padding_size) + i;
            req.operation = "bottom_padding";
            start_item(req);
            finish_item(req);
        end
        
        $fclose(test_image_file);
        `uvm_info("SEQ_DONE", "Image sequence completed", UVM_LOW)
    endtask
endclass

// =============================================================================
// Base Test
// =============================================================================
class imageconv_base_test extends uvm_test;
    `uvm_component_utils(imageconv_base_test)
    
    imageconv_env env;
    
    // Test parameters
    string project_dir;
    string test_image_path;
    string golden_result_path;
    bit [71:0] filter_coeffs;
    int image_width, image_height;
    
    function new(string name = "imageconv_base_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    
    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        
        // Set default test parameters
        project_dir = "C:/Users/Theeban/Documents/Vivado/FPGA-ImageConvolution";
        set_test_parameters();
        
        // Configure the environment
        uvm_config_db#(string)::set(this, "*", "project_dir", project_dir);
        uvm_config_db#(string)::set(this, "*", "golden_result_path", golden_result_path);
        uvm_config_db#(int)::set(this, "*", "image_width", image_width);
        uvm_config_db#(int)::set(this, "*", "image_height", image_height);
        
        env = imageconv_env::type_id::create("env", this);
    endfunction
    
    virtual function void set_test_parameters();
        // Override in derived tests
        test_image_path = {project_dir, "/tests/01_delta_point.pgm"};
        golden_result_path = {project_dir, "/tests/01_delta_point_identity_golden.pgm"};
        filter_coeffs = {8'd0, 8'd0, 8'd0, 8'd0, 8'd1, 8'd0, 8'd0, 8'd0, 8'd0}; // Identity
        image_width = 512;
        image_height = 3;
    endfunction
    
    virtual task run_phase(uvm_phase phase);
        imageconv_image_sequence seq;
        
        phase.raise_objection(this);
        
        seq = imageconv_image_sequence::type_id::create("image_seq");
        seq.test_image_path = test_image_path;
        seq.filter_coeffs = filter_coeffs;
        seq.project_dir = project_dir;
        
        seq.start(env.agent.sqr);
        
        #10000; // Allow time for processing
        
        phase.drop_objection(this);
    endtask
endclass

// =============================================================================
// Specific Test Cases
// =============================================================================

// Test 1: Delta Point with Identity Filter
class test_delta_point_identity extends imageconv_base_test;
    `uvm_component_utils(test_delta_point_identity)
    
    function new(string name = "test_delta_point_identity", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    
    virtual function void set_test_parameters();
        test_image_path = {project_dir, "/tests/01_delta_point.pgm"};
        golden_result_path = {project_dir, "/tests/01_delta_point_identity_golden.pgm"};
        filter_coeffs = {8'd0, 8'd0, 8'd0, 8'd0, 8'd1, 8'd0, 8'd0, 8'd0, 8'd0}; // Identity
        image_width = 512;
        image_height = 3;
    endfunction
endclass

// Test 7b: Hinton with Sharpen Filter (full test)
class test_hinton_sharpen extends imageconv_base_test;
    `uvm_component_utils(test_hinton_sharpen)
    
    function new(string name = "test_hinton_sharpen", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    
    virtual function void set_test_parameters();
        test_image_path = {project_dir, "/tests/07_hinton.pgm"};
        golden_result_path = {project_dir, "/tests/07_hinton_sharpen_golden.pgm"};
        filter_coeffs = {8'd0, -8'd1, 8'd0, -8'd1, 8'd5, -8'd1, 8'd0, -8'd1, 8'd0}; // Sharpen
        image_width = 512;
        image_height = 512;
    endfunction
endclass

// =============================================================================
// Interface
// =============================================================================
interface imageconv_interface(input bit clk);
    logic reset;
    logic i_valid;
    logic i_ready;
    logic o_valid;
    logic o_ready;
    logic [71:0] i_f;
    logic [7:0] i_x;
    logic [7:0] o_y;
    
    // Clocking blocks for clean signal handling
    clocking driver_cb @(posedge clk);
        output i_f, i_x, i_valid, i_ready;
        input o_valid, o_ready, o_y;
    endclocking
    
    clocking monitor_cb @(posedge clk);
        input i_f, i_x, i_valid, i_ready, o_valid, o_ready, o_y;
    endclocking
    
    modport driver_mp (clocking driver_cb, input clk, reset);
    modport monitor_mp (clocking monitor_cb, input clk, reset);
endinterface

// =============================================================================
// Top-level Testbench Module
// =============================================================================
module imageconv_tb_top;
    bit clk;
    
    // Generate 50MHz clock
    initial begin
        clk = 0;
        forever #10ns clk = ~clk; // 20ns period = 50MHz
    end
    
    // Interface instance
    imageconv_interface dut_if(clk);
    
    // DUT instance
    ImageConv dut (
        .clk(clk),
        .reset(dut_if.reset),
        .i_valid(dut_if.i_valid),
        .i_ready(dut_if.i_ready),
        .o_valid(dut_if.o_valid),
        .o_ready(dut_if.o_ready),
        .i_f(dut_if.i_f),
        .i_x(dut_if.i_x),
        .o_y(dut_if.o_y)
    );
    
    // Reset generation
    initial begin
        dut_if.reset = 1;
        #100ns;
        dut_if.reset = 0;
    end
    
    initial begin
        // Set interface in config DB
        uvm_config_db#(virtual imageconv_interface)::set(null, "*", "vif", dut_if);
        
        // Run the test
        run_test();
    end
    
endmodule