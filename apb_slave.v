// APB Slave: 16 x 32-bit register block
// - Zero wait state (PREADY always 1)
// - Word addressing: PADDR[5:2] selects the register
// - PADDR[7:6] must be 2'b00, otherwise PSLVERR is asserted
//   (write is ignored, read returns 0)

module apb_slave (
    input  wire        PCLK,
    input  wire        PRESETn,
    input  wire        PSEL,
    input  wire        PENABLE,
    input  wire        PWRITE,
    input  wire [7:0]  PADDR,
    input  wire [31:0] PWDATA,
    output wire [31:0] PRDATA,
    output wire        PREADY,
    output wire        PSLVERR
);

    reg [31:0] mem [0:15];
    integer i;

    wire       addr_valid = (PADDR[7:6] == 2'b00);
    wire [3:0] word_addr  = PADDR[5:2];

    // Access phase = PSEL and PENABLE both high
    wire access = PSEL & PENABLE;

    assign PREADY  = 1'b1;
    assign PSLVERR = access & PREADY & ~addr_valid;

    // Write logic (happens in the access phase)
    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            for (i = 0; i < 16; i = i + 1)
                mem[i] <= 32'h0000_0000;
        end else if (access && PREADY && PWRITE && addr_valid) begin
            mem[word_addr] <= PWDATA;
        end
    end

    // Read logic
    assign PRDATA = (PSEL && !PWRITE && addr_valid) ? mem[word_addr] : 32'h0000_0000;

endmodule
