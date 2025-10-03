
module stop(
    input wire f,
    output reg finish
);
initial begin
    finish <= 1'b0;
end
always@(f) begin
    if (f == 1'b1) begin
        finish <= 1'b1;
    end
end
endmodule

module pc(
    input wire rst,
    input wire clk,
    input wire stall,
    input wire banch_enable,
    input wire finish,
    input wire [31:0] b_j_add,
    output reg [31:0] pcv,
    output reg enable
);
reg start;
initial begin
    pcv <= 32'b00000000000000000000000000000000;
    start <= 1'b0;
    enable <= 1'b0;
end
always@(posedge clk && clk == 1'b1, banch_enable) begin
    if (finish == 1'b0 && stall == 1'b0) begin
        if (rst == 1'b1) begin
            pcv = 32'b00000000000000000000000000000000;
        end
        else begin
            enable = 1'b1;
            
            if (banch_enable == 1'b1 && start == 1'b1) begin
                pcv = b_j_add;
            end
            
            if (banch_enable == 1'b0 && start == 1'b1) begin
                pcv = pcv + 4;
            end
            if (start == 1'b0) begin
                start = 1'b1;
            end
            if (start == 1'b1) begin
                enable = 1'b1;
            end
        
        end
    end

end
endmodule

module instr_mem(
    input wire enable,
    input wire [31:0] pcv, //pcv
    input wire rst, //rst
    output reg [31:0] data,
    output reg finish,
    output reg [31:0] pcv_v
);
reg [31:0] insmem [0:511];
initial begin
    $readmemb("CPU_instruction.bin", insmem);
    pcv_v <= 32'b00000000000000000000000000000000;
end
always@(*) begin
    if (enable == 1'b1) begin
        data = insmem[pcv >> 2];
        finish = 1'b0;
        pcv_v = pcv;
        if (data == 32'b11111111111111111111111111111111) begin
            finish <= 1'b1;
        end
    end
    else begin
    data <= 32'b00000000000000000000000000000000;
    pcv_v <= 32'b00000000000000000000000000000000;
    end

    
    
end
endmodule

module if_id(
    input wire clk,
    input wire rst,
    input wire stall,
    input wire finish,
    input wire [31:0] pcv,
    input wire [31:0] data,
    output reg [31:0] pc_id,
    output reg [31:0] data_id,
    output reg finish_id
);
always @(rst) begin
    if (rst == 1'b1) begin
        pc_id <= 32'b00000000000000000000000000000000;
        data_id <= 32'b00000000000000000000000000000000;
    end
end
always @(posedge clk && clk == 1'b1) begin
    if (finish == 1'b0 && stall == 1'b0) begin
            pc_id = pcv;
            data_id = data;
            finish_id = finish;
        end
    else begin
        finish_id = finish;
    end

    
end
endmodule

module regfile(   // now, not implememt data transfer to deal with late
    input wire rst,
    input wire finish_id,
    input wire [4:0] rs_add,
    input wire [4:0] rt_add,
    input wire [4:0] rd_add,
    input wire [31:0] rd_data,
    input wire [6:0] control, 
    input wire writeback_enable,
    output reg [31:0] rs_data,
    output reg [31:0] rt_data,
    output reg finish_reg
);//control[6]: load, control[5]: jump; control[4]: banch control[3]: memery save, control[2]: rs, control[1]: rt, control[0]: rd(write reg back), 1:open, 0:close

reg [31:0] reg_store [0:32];
integer j;
integer i;
initial begin
    for (j = 0; j < 32; j = j + 1)
        reg_store[j] <= 32'b00000000000000000000000000000000;
end

always @(rst) begin
    if (rst == 1'b1) begin
        rs_data <= 32'b00000000000000000000000000000000;
        rt_data <= 32'b00000000000000000000000000000000;
    end

end

always @(*) begin
    //$display(" writeback_enable: %b.", writeback_enable);
    //$display("rd_data: %b.", rd_data);
    if (rst == 1'b0 && writeback_enable == 1'b1) begin
        reg_store[rd_add] = rd_data; 
    end

    if (rst == 1'b0 && control[2] == 1'b1 ) begin
        rs_data = reg_store[rs_add];
    end
    if (rst == 1'b0 && control[1] == 1'b1) begin
        rt_data = reg_store[rt_add];
    end

end
always @(*) begin  
    finish_reg = finish_id;
end
endmodule

module control_unit(
    input wire [31:0] instr_data,
    //input wire clk,
    input wire [31:0] pc_id,
    output reg [4:0] rs_add_ctr,
    output reg [4:0] rt_add_ctr,
    output reg [4:0] rd_add_ctr,
    output reg [31:0] sa_imm_data,
    output reg [5:0] alu_op_ctr,  
    output reg [5:0] alu_func_ctr,
    output reg [6:0] control,
    output reg [31:0] pc_ctr
); //control[6]: load, control[5]: jump; control[4]: banch control[3]: memery save, control[2]: rs, control[1]: rt, control[0]: rd(write reg back), 1:open, 0:close
reg [5:0] opcode;
reg [5:0] func; 
always @(*) begin
    opcode = instr_data[31:26];
    func = instr_data[5:0];
    if (opcode == 6'b000000) begin
        rs_add_ctr = instr_data[25:21];
        rt_add_ctr = instr_data[20:16];
        rd_add_ctr = instr_data[15:11];
        sa_imm_data = instr_data[10:6];
        case(func)
        6'b001000: begin //jr
            control = 7'b0100100;
        end
        default:
            control = 7'b0000111;
        endcase
    end
    else begin
        rs_add_ctr = instr_data[25:21];
        sa_imm_data = instr_data[15:0];
        rd_add_ctr =  instr_data[20:16];
        rt_add_ctr = 5'b00000;
        case(opcode)
        6'b100011: begin // lw
            control = 7'b1000101;
        end
        6'b101011: begin //sw
            control = 7'b0001110;
            rt_add_ctr = instr_data[20:16];
            rd_add_ctr = 5'b00000;
        end
        6'b000100: begin //beq
            control = 7'b0010110;
            rt_add_ctr = instr_data[20:16];
            rd_add_ctr = 5'b00000;
            sa_imm_data = $signed(instr_data[15:0]);
        end
        6'b000101: begin //bne
            control = 7'b0010110;
            rt_add_ctr = instr_data[20:16];
            rd_add_ctr = 5'b00000;
            sa_imm_data = $signed(instr_data[15:0]);
        end
        6'b000010: begin //j
            control = 7'b0100000;
            rs_add_ctr = 5'b00000;
            rt_add_ctr = 5'b00000;
            rd_add_ctr = 5'b00000;
            sa_imm_data = instr_data[25:0];
        end
        6'b000011: begin  //jal
            control = 7'b0100001; // write pc + 4 into $ra register
            rs_add_ctr = 5'b00000;
            rt_add_ctr = 5'b00000;
            rd_add_ctr = 5'b11111; // $ra, 31
            sa_imm_data = instr_data[25:0];
        end
        default:
            control = 7'b0000101;
        endcase
    end
    alu_op_ctr = instr_data[31:26];
    alu_func_ctr = instr_data[5:0];
    pc_ctr = pc_id;

end
endmodule

module banch_choose(
    input wire [31:0] rs_data,
    input wire [31:0] rt_data,
    input wire [31:0] branch_rs_data,
    input wire [31:0] branch_rt_data,
    input wire branch_rs,
    input wire branch_rt,
    input wire change,
    output wire [31:0] final_b_rs,
    output wire [31:0] final_b_rt
);
reg [31:0] temp_rs;
reg [31:0] temp_rt;
always @(branch_rs, branch_rt, change) begin
    if (branch_rs == 1'b1) begin
        temp_rs = branch_rs_data;
    end
    else begin
        temp_rs = rs_data;
    end

    if (branch_rt == 1'b1) begin
        temp_rt = branch_rt_data;
    end
    else begin
        temp_rt = rt_data;
    end
end
assign final_b_rs = temp_rs;
assign final_b_rt = temp_rt;
endmodule

module banch_jump(
    input wire [5:0] alu_op_ctr,
    input wire [5:0] alu_func_ctr,
    input wire [31:0] pc_ctr,
    input wire [31:0] rs_data,
    input wire [31:0] rt_data,
    input wire [31:0] sa_imm_data,
    output wire [31:0] b_j_add,
    output wire banch_enable
);
parameter Beq = 6'b000100;
parameter Bne = 6'b000101;
parameter J = 6'b000010;
parameter Jal = 6'b000011;
parameter Jr = 6'b001000;
wire signed [31:0] address = pc_ctr;
wire signed [31:0] banch_add = sa_imm_data;
reg [31:0] temp;
reg [31:0]temp2;
reg [31:0]temp3;
reg enable;
reg[4:0] temp_link_rd_add;
reg [31:0] temp_link_rd_data;
reg temp_link_wb;

initial begin
    enable = 1'b0;
    temp = 32'b00000000000000000000000000000000;
end
always @(*) begin
    temp_link_rd_add = 5'b00000;
    temp_link_rd_data = 32'b00000000000000000000000000000000;
    temp = 32'b00000000000000000000000000000000;
    enable = 1'b0;
    temp_link_wb = 1'b0;
    if (alu_op_ctr == 6'b000000) begin  //jr
        if (alu_func_ctr == 6'b001000) begin
            temp = rs_data;
            enable = 1'b1;
        end
        else begin
            enable = 1'b0;
        end
    end
    else begin
    case(alu_op_ctr)
    Beq: begin
        if (rs_data == rt_data) begin
            temp = address >> 2;
            temp2 = temp + banch_add;
            temp3 = temp2 << 2;
            temp = temp3 + 4;
            enable = 1'b1;
        end
        else begin
            enable = 1'b0;
        end
    end
    Bne: begin
        if (~(rs_data == rt_data)) begin
            temp = address >> 2;
            temp2 = temp + banch_add;
            temp3 = temp2 << 2;
            temp = temp3 + 4;
            enable = 1'b1;
        end
        else begin
            enable = 1'b0;
        end
    end
    J: begin
        temp = sa_imm_data << 2;
        enable = 1'b1;
    end
    Jal: begin
        temp = sa_imm_data << 2;
        enable = 1'b1;
        end
    default:
        enable = 1'b0;
    endcase
    end

end
assign b_j_add = temp;
assign banch_enable = enable;
assign link_rd_add = temp_link_rd_add;
assign link_rd_data = temp_link_rd_data;
assign link_wb = temp_link_wb;

endmodule

module id_ex(
    input wire stall,
    input wire clk,
    input wire rst,
    input wire finish_reg,
    input wire [4:0] rs_add_id,
    input wire [4:0] rt_add_id,
    input wire [31:0] rs_data_id,
    input wire [31:0] rt_data_id,
    input wire [5:0] alu_op_id,
    input wire [5:0] alu_func_id,
    input wire [4:0] rd_add_id,
    input wire [31:0] pc_data_id,
    input wire [6:0] control_id,
    //input wire [5:0] stall,
    input wire [31:0] sa_imm,
    output reg [4:0] rs_add_ex,
    output reg [4:0] rt_add_ex,
    output reg [31:0] rs_data_ex,
    output reg [31:0] rt_data_ex, 
    output reg [31:0] sa_imm_data_ex, // sa, imm, .. other register
    output reg [5:0] alu_op_ex,
    output reg [5:0] alu_func_ex,
    output reg [4:0] rd_add_ex,
    output reg [31:0] pc_data_ex,
    output reg [6:0] control_ex,
    output reg finish_ex
);   //now, not consider late and stall

always @(rst) begin
    if (rst == 1'b1 && finish_reg == 1'b0) begin
        rs_add_ex = 5'b00000;
        rt_add_ex = 5'b00000;
        rs_data_ex = 32'b00000000000000000000000000000000;
        rt_data_ex = 32'b00000000000000000000000000000000;
        sa_imm_data_ex = 32'b00000000000000000000000000000000;
        alu_op_ex = 6'b000000;
        alu_func_ex = 6'b000000;
        rd_add_ex = 5'b00000;
        control_ex = 7'b0000000;
        pc_data_ex = 32'b00000000000000000000000000000000;
        finish_ex = 1'b0;
    end
end
always @(posedge clk && clk == 1'b1) begin
    if (rst == 1'b0 && finish_reg == 1'b0 && stall == 1'b0) begin
        rs_add_ex = rs_add_id;
        rt_add_ex = rt_add_id;
        rs_data_ex = rs_data_id;
        rt_data_ex = rt_data_id;
        sa_imm_data_ex = sa_imm;
        alu_op_ex = alu_op_id;
        alu_func_ex = alu_func_id;
        rd_add_ex = rd_add_id;
        control_ex = control_id;
        pc_data_ex = pc_data_id;
        finish_ex = finish_reg;
    end
    if (rst == 1'b0 && finish_reg == 1'b1&& stall == 1'b0) begin
        finish_ex = finish_reg;
    end
    //$display(" c3: %b.", pc_data_ex);
    //$display(" id_ex: %b.", alu_op_ex);
    //$display(" id_ex_control_ex: %b.", control_ex);
    //$display(" finish_ex: %b.", finish_ex);
end
endmodule

module hazard(
    input wire [5:0] alu_op_ctr,
    input wire [5:0] alu_func_ctr,
    input wire [4:0] rs_add_ctr,
    input wire [4:0] rt_add_ctr,
    input wire [4:0] rs_add_ex,
    input wire [4:0] rt_add_ex,
    input wire [4:0] rd_add_alu,
    input wire [6:0] control_alu,
    input wire [4:0] rd_add_mem,
    input wire [4:0] rd_add_wb,
    input wire [6:0] control_mem,
    input wire writeback_enable_wb,
    input wire [31:0] rd_data_alu,
    input wire [31:0] rd_data_mem,
    input wire [31:0] rd_data_wb,
    output wire switch_rs,
    output wire switch_rt,
    output wire [31:0] new_rs_data,
    output wire [31:0] new_rt_data,
    output wire branch_rs,
    output wire branch_rt,
    output wire [31:0] branch_rs_data,
    output wire [31:0] branch_rt_data,
    output wire change,
    output wire stall
);
reg temp_stall;
reg temp_change;
reg temp_rs;
reg temp_rt;
reg temp_b_rs;
reg temp_b_rt;
reg [31:0] temp_rs_data;
reg [31:0] temp_rt_data;
reg [31:0] temp_b_rs_data;
reg [31:0] temp_b_rt_data;
initial begin
    temp_rs = 1'b0;
    temp_rt = 1'b0;
    temp_b_rs = 1'b0;
    temp_b_rt = 1'b0;
    temp_change = 1'b0;
end
always @(*) begin
    if (rs_add_ex == rd_add_mem && control_mem[0] == 1'b1) begin
        temp_rs = 1'b1;
        temp_rs_data = rd_data_mem;
    end
    else if (rs_add_ex == rd_add_wb && writeback_enable_wb == 1'b1) begin
        temp_rs = 1'b1;
        temp_rs_data = rd_data_wb;
    end
    else begin
        temp_rs = 1'b0;
        temp_rs_data = 32'b00000000000000000000000000000000;
    end
    
    if (rt_add_ex == rd_add_mem && control_mem[0] == 1'b1) begin
        temp_rt = 1'b1;
        temp_rt_data = rd_data_mem;
    end
    else if (rt_add_ex == rd_add_wb && writeback_enable_wb == 1'b1) begin
        temp_rt = 1'b1;
        temp_rt_data = rd_data_wb;
    end
    else begin
        temp_rt = 1'b0;
        temp_rt_data = 32'b00000000000000000000000000000000;
    end    
end
always @(*) begin
    temp_b_rs = 1'b0;
    temp_b_rs_data = 32'b00000000000000000000000000000000;
    temp_b_rt = 1'b0;
    temp_b_rt_data = 32'b00000000000000000000000000000000;
    temp_stall = 1'b0;
    //$display(" alu_func_ctr: %b.", alu_func_ctr);
    if (alu_op_ctr == 6'b000100 || alu_op_ctr == 6'b000101 || alu_func_ctr == 6'b001000) begin
        if (rs_add_ctr == rd_add_alu && control_alu[6] == 1'b0) begin
            temp_b_rs = 1'b1;
            temp_b_rs_data = rd_data_alu;
        end
        else if (rs_add_ctr == rd_add_alu && control_alu[6] == 1'b1)begin
            temp_stall = 1'b1;
        end
        else begin
            temp_change = temp_change + 1;
        end

        if (rt_add_ctr == rd_add_alu && control_alu[6] == 1'b0) begin
            temp_b_rt = 1'b1;
            temp_b_rt_data = rd_data_alu;
        end
        else if (rt_add_ctr == rd_add_alu && control_alu[6] == 1'b1)begin
            temp_stall = 1'b1;
        end
        else begin
            temp_change = temp_change + 1;
        end

        if (rs_add_ctr == rd_add_mem) begin
            temp_b_rs = 1'b1;
            temp_b_rs_data = rd_data_mem;
            temp_stall = 1'b0;
        end
        else begin
            temp_change = temp_change + 1;
        end


        if (rt_add_ctr == rd_add_mem) begin
            temp_b_rt = 1'b1;
            temp_b_rt_data = rd_data_mem;
            temp_stall = 1'b0;
        end
        else begin
            temp_change = temp_change + 1;
        end

    end
end
assign change = temp_change;
assign stall = temp_stall;
assign switch_rs = temp_rs;
assign switch_rt = temp_rt;
assign new_rs_data = temp_rs_data;
assign new_rt_data = temp_rt_data;
assign branch_rs = temp_b_rs;
assign branch_rt = temp_b_rt;
assign branch_rs_data = temp_b_rs_data;
assign branch_rt_data = temp_b_rt_data;
endmodule

module R_type_forward(
    input wire [31:0] rs_data,
    input wire [31:0] rt_data,
    input wire switch_rs,
    input wire switch_rt,
    input wire [31:0] new_rs_data,
    input wire [31:0] new_rt_data,
    output wire [31:0] final_rs,
    output wire [31:0] final_rt
);
reg [31:0] temp_rs;
reg [31:0] temp_rt;
always @(*) begin
    if(switch_rs == 1'b1) begin
        temp_rs = new_rs_data;
    end
    else begin
        temp_rs = rs_data;
    end

    if(switch_rt == 1'b1) begin
        temp_rt = new_rt_data;
    end
    else begin
        temp_rt = rt_data;
    end
end
assign final_rs = temp_rs;
assign final_rt = temp_rt;
endmodule

module alu(
    input wire [31:0] reg_rs, //data
    input wire [31:0] reg_rt, //data
    input wire [31:0] reg_sa_imm, //data
    input wire [31:0] reg_pc,
    input wire [4:0] reg_rd,
    input wire [5:0] alu_op,
    input wire [5:0] alu_func,
    input wire [6:0] control_ex,
    input wire finish_ex,
    output reg [4:0] alu_rd,
    output reg [31:0] result,
    output reg [6:0] alu_control,
    output reg [31:0] alu_pc,
    output reg [31:0] ori_alu_rt_data,
    output reg finish_alu

);
parameter Add = 6'b100000;
parameter Addu = 6'b100001;
parameter Addi = 6'b001000;
parameter Addiu = 6'b001001;
parameter Sub = 6'b100010;
parameter Subu = 6'b100011;
parameter And = 6'b100100;
parameter Andi = 6'b001100;
parameter Or = 6'b100101;
parameter Ori = 6'b001101;
parameter Xor = 6'b100110;
parameter Xori = 6'b001110;
parameter Nor = 6'b100111;
parameter Slt = 6'b101010;
parameter Sra = 6'b000011;
parameter Srav = 6'b000111;
parameter Sll = 6'b000000;
parameter Sllv = 6'b000100;
parameter Srl = 6'b000010;
parameter Srlv = 6'b000110;
parameter Beq = 6'b000100;
parameter Bne = 6'b000101;
parameter Lw = 6'b100011;
parameter Sw = 6'b101011;
parameter J = 6'b000010;
parameter Jal = 6'b000011;
parameter Jr = 6'b001000;
wire signed [31:0]as = reg_rs;
wire signed [31:0]bs = reg_rt;
wire signed [15:0]cs = reg_sa_imm;
reg [31:0] address;
reg [31:0] address1;
reg [31:0] temp;
reg [32:0] res;
always @(*) begin
    if (alu_op == 6'b000000) begin
        
        case(alu_func)
        Add: begin
            res = as + bs;
        end
        Addu: begin
            res = reg_rs + reg_rt;
        end
        Sub: begin
            res = as - bs;
        end
        Subu: begin
            res = reg_rs - reg_rt;
        end
        And: begin
            res = reg_rs & reg_rt;
        end
        Nor: begin
            res = ~(reg_rs | reg_rt);
        end
        Or: begin
            res = reg_rs | reg_rt;
        end
        Xor: begin
            res = reg_rs ^ reg_rt;
        end
        Slt: begin
            if (as < bs) begin
                res = 1;
            end 
            else begin
                res = 0;
            end
        end

        Sll: begin
            res = reg_rt << reg_sa_imm;
        end
        Sllv: begin
            res = reg_rt << reg_rs;
        end
        Srl: begin
            res = reg_rt >> reg_sa_imm;
        end
        Srlv: begin
            res = reg_rt >> reg_rs;

        end
        Sra: begin
            res = bs >>> reg_sa_imm;
        end
        Srav: begin
            res = bs >>> as;
        end
        Jr: begin
            res = reg_rs;
        end
        default:
            res = reg_rs + reg_rt; 
        endcase
    end
    else begin
        case(alu_op)
        Addi: begin
            res <= as + cs;
        end
        Addiu: begin
            res = reg_rs + reg_sa_imm;
        end
        Andi: begin
            res= as & reg_sa_imm;
        end
        Ori: begin
            res = as | reg_sa_imm;
        end
        Xori: begin
            res = as ^ reg_sa_imm;
        end
        Beq: begin
            res = reg_rs - reg_rt;
        end
        Bne: begin
            res = reg_rs - reg_rt;
        end
        Lw: begin
            res = as + cs;
        end
        Sw: begin
            res = as + cs;
        end
        J: begin
            address = reg_sa_imm << 2;
            address1 = reg_pc + 4;
            res = address1;
        end
        Jal: begin
            address = reg_sa_imm << 2;
            address1 = reg_pc + 4;
            res = address1;
        end
        default:
            res = reg_rs + reg_rt; 
        endcase

    end
    result = res[31:0];
    alu_rd = reg_rd;
    alu_control = control_ex;
    alu_pc = reg_pc;
    ori_alu_rt_data = reg_rt;
    finish_alu = finish_ex;

end
endmodule

module ex_mem(
    input wire clk,
    input wire rst,
    input wire finish_alu,
    input wire [6:0] control_ex,
    input wire [31:0] result_ex,
    input wire [31:0] pc_data_ex,
    input wire [4:0] rd_add_ex,
    input wire [31:0] rt_data_ex, // for save instruction
    output reg [6:0] control_mem,
    output reg [31:0] result_mem,
    output reg [31:0] pc_data_mem,
    output reg [31:0] rt_data_mem,
    output reg [4:0] rd_add_mem,
    output reg finish_mem
);
always @(posedge clk && clk == 1'b1) begin
    if (rst == 1'b1  && finish_alu == 1'b0) begin
        control_mem = 7'b0000000;
        result_mem = 32'b00000000000000000000000000000000;
        pc_data_mem = 32'b00000000000000000000000000000000;
        rd_add_mem = 5'b00000;
        rt_data_mem = 32'b00000000000000000000000000000000;
        finish_mem = 1'b0;
    end
    if (rst == 1'b0  && finish_alu == 1'b0) begin
        control_mem = control_ex;
        result_mem = result_ex;
        pc_data_mem = pc_data_ex;
        rd_add_mem = rd_add_ex;
        rt_data_mem = rt_data_ex;
        finish_mem = finish_alu;
    end
    if (rst == 1'b0  && finish_alu == 1'b1) begin
        finish_mem = finish_alu;
    end


end
endmodule

module Mainmemory(
    //input wire clk,
    input wire rst,
    input wire finish_mem,
    input wire [6:0] control_mem,
    input wire [31:0] result_mem, //offset
    input wire [4:0] rd_add_mem,  // load/save regsiter
    input wire [31:0] rt_data_mem, // writeback data
    output reg [31:0] writeback_reg_data,
    output reg writeback_enable,
    output reg [4:0] wirteback_reg_address,
    output reg finish_main // maybe same as rd_add_men
);
reg [31:0] data_store [0:511]; // should be 511 (512 block)
integer i;
integer j;
integer fw;
initial begin
    for (i = 0; i < 512; i = i + 1)
        data_store[i] <= 32'b00000000000000000000000000000000;
end
always @(rst) begin
    if (rst == 1'b1) begin
        writeback_reg_data = 32'b00000000000000000000000000000000;
        wirteback_reg_address = 5'b00000;
        writeback_enable = 1'b0;
    end
end
always@(*) begin
    
    if (rst == 1'b0 && control_mem[6] == 1'b1  && finish_mem == 1'b0) begin //load
        writeback_reg_data = data_store[result_mem >> 2];
        wirteback_reg_address = rd_add_mem;
        writeback_enable = 1'b1;
        
    end
    else if (rst == 1'b0 && control_mem[3] == 1'b1  && finish_mem == 1'b0) begin // save
        data_store[result_mem >> 2] = rt_data_mem;
        writeback_reg_data = 32'b00000000000000000000000000000000;
        wirteback_reg_address = 5'b00000;
        writeback_enable = 1'b0;
    end
    else begin // other
        writeback_reg_data = result_mem;
        wirteback_reg_address = rd_add_mem;
        writeback_enable = control_mem[0];
    end
    
    if (finish_mem == 1'b1) begin
        fw = $fopen("data.bin", "w");
        for (j = 0; j < 512; j = j + 1) begin
            $fwrite(fw, "%b\n", data_store[j]);
        end
    end

    finish_main = finish_mem;
    
end
endmodule

module mem_wb(
    input wire clk,
    input wire finish_main,
    input wire rst,
    input wire [31:0] writeback_reg_data_mem,
    input wire writeback_enable_mem,
    input wire [4:0] wirteback_reg_address_mem,
    output reg [31:0] writeback_reg_data_wb,
    output reg writeback_enable_wb,
    output reg [4:0] wirteback_reg_address_wb
    //output reg finai_finish
);
always @(posedge clk&& clk == 1'b1) begin
    if (rst == 1'b1 && finish_main == 1'b0) begin
        writeback_reg_data_wb = 32'b00000000000000000000000000000000;
        writeback_enable_wb = 1'b0;
        wirteback_reg_address_wb = 32'b00000000000000000000000000000000;
        //finai_finish = 1'b0;
    end
    if(rst == 1'b0 && finish_main == 1'b0) begin
        writeback_reg_data_wb = writeback_reg_data_mem; 
        writeback_enable_wb = writeback_enable_mem;
        wirteback_reg_address_wb = wirteback_reg_address_mem;
        //finai_finish = finish_main;
    end
end
endmodule

module CPU(
    input wire CLK
);
wire stall;
wire f;
wire finish;
wire [31:0] pcv;
wire enable;
wire [31:0] b_j_add;
wire banch_enable;

stop stop1(.f(f), .finish(finish));

pc pc1 (
    .stall(stall),
    .clk(CLK),
    .banch_enable(banch_enable),
    .b_j_add(b_j_add),
    .finish(finish),
    .pcv(pcv),
    .enable(enable)
);

wire [31:0] data;
wire [31:0] pcv_v;
instr_mem instr_mem1(
    .enable(enable),
    .pcv(pcv),
    .data(data),
    .finish(f),
    .pcv_v(pcv_v)
);

wire [31:0] pc_id;
wire [31:0] data_id;
wire finish_id;
if_id if_id1 (
    .stall(stall),
    .clk(CLK),
    .finish(finish),
    .pcv(pcv_v),
    .data(data), 
    .pc_id(pc_id),
    .data_id(data_id),
    .finish_id(finish_id)                                                                                                                                                                                                                                                                                                                                                                                                                      
);
wire [4:0] rs_add_ctr;
wire [4:0] rt_add_ctr;
wire [4:0] rd_add_ctr;
wire [31:0] sa_imm_data;
wire [5:0] alu_op_ctr;
wire [5:0] alu_func_ctr;
wire [6:0] control;
wire [31:0] pc_ctr;
wire branch_rs;
wire branch_rt;
wire [31:0] branch_rs_data;
wire [31:0] branch_rt_data;

control_unit control_unit1(
    .instr_data(data_id),
    .pc_id(pc_id),
    .rs_add_ctr(rs_add_ctr),
    .rt_add_ctr(rt_add_ctr),
    .rd_add_ctr(rd_add_ctr),
    .sa_imm_data(sa_imm_data),
    .alu_op_ctr(alu_op_ctr),
    .alu_func_ctr(alu_func_ctr),
    .control(control),
    .pc_ctr(pc_ctr)
);
wire [31:0] rd_data;
wire [4:0] rd_wb;
wire writeback_enable;
wire [31:0] rs_data;
wire [31:0] rt_data;
wire finish_reg;

regfile regfile1(
    .finish_id(finish_id),
    .rs_add(rs_add_ctr),
    .rt_add(rt_add_ctr),
    .rd_add(rd_wb),
    .rd_data(rd_data),
    .control(control),
    .writeback_enable(writeback_enable),
    .rs_data(rs_data),
    .rt_data(rt_data),
    .finish_reg(finish_reg)
);
wire [31:0] final_b_rs;
wire [31:0] final_b_rt;
wire change;

banch_choose banch_choose1(
    .rs_data(rs_data),
    .rt_data(rt_data),
    .branch_rs_data(branch_rs_data),
    .branch_rt_data(branch_rt_data),
    .branch_rs(branch_rs),
    .branch_rt(branch_rt),
    .change(change),
    .final_b_rs(final_b_rs),
    .final_b_rt(final_b_rt)
);

banch_jump banch_jump1(
    .alu_op_ctr(alu_op_ctr),
    .alu_func_ctr(alu_func_ctr),
    .pc_ctr(pc_ctr),
    .rs_data(final_b_rs),
    .rt_data(final_b_rt),
    .sa_imm_data(sa_imm_data),
    .b_j_add(b_j_add),
    .banch_enable(banch_enable)
);

wire [4:0] rs_add_ex;
wire [4:0] rt_add_ex;
wire [31:0] rs_data_ex;
wire [31:0] rt_data_ex;
wire [31:0] sa_imm_data_ex;
wire [5:0] alu_op_ex;
wire [5:0] alu_func_ex;
wire [4:0] rd_add_ex;
wire [31:0] pc_data_ex;
wire [6:0] control_ex;
wire finish_ex;

id_ex id_ex1(
    .stall(stall),
    .clk(CLK),
    .finish_reg(finish_reg),
    .rs_add_id(rs_add_ctr),
    .rt_add_id(rt_add_ctr),
    .rs_data_id(rs_data),
    .rt_data_id(rt_data),
    .alu_op_id(alu_op_ctr),
    .alu_func_id(alu_func_ctr),
    .rd_add_id(rd_add_ctr),
    .pc_data_id(pc_ctr),
    .control_id(control),
    .sa_imm(sa_imm_data),
    .rs_add_ex(rs_add_ex),
    .rt_add_ex(rt_add_ex),
    .rs_data_ex(rs_data_ex),
    .rt_data_ex(rt_data_ex),
    .sa_imm_data_ex(sa_imm_data_ex),
    .alu_op_ex(alu_op_ex),
    .alu_func_ex(alu_func_ex),
    .rd_add_ex(rd_add_ex),
    .pc_data_ex(pc_data_ex),
    .control_ex(control_ex),
    .finish_ex(finish_ex)
);
wire switch_rs;
wire switch_rt;
wire [31:0] new_rs_data;
wire [31:0] new_rt_data;
wire [31:0] final_rs;
wire [31:0] final_rt;

R_type_forward R_type_forward1(
    .rs_data(rs_data_ex),
    .rt_data(rt_data_ex),
    .switch_rs(switch_rs),
    .switch_rt(switch_rt),
    .new_rs_data(new_rs_data),
    .new_rt_data(new_rt_data),
    .final_rs(final_rs),
    .final_rt(final_rt)
);

wire [31:0] result;
wire [4:0] alu_rd;
wire [31:0] alu_pc;
wire [6:0] alu_control;
wire [31:0] ori_alu_rt_data;
wire finish_alu;
alu alu1(
    .reg_rs(final_rs),
    .reg_rt(final_rt),
    .reg_sa_imm(sa_imm_data_ex),
    .reg_pc(pc_data_ex),
    .reg_rd(rd_add_ex),
    .alu_op(alu_op_ex),
    .finish_ex(finish_ex),
    .control_ex(control_ex),
    .alu_func(alu_func_ex),
    .result(result),
    .alu_rd(alu_rd),
    .alu_pc(alu_pc),
    .alu_control(alu_control),
    .ori_alu_rt_data(ori_alu_rt_data),
    .finish_alu(finish_alu)
);
wire [6:0] control_mem;
wire [31:0] result_mem;
wire [31:0] pc_data_mem;
wire [31:0] rt_data_mem;
wire [4:0] rd_add_mem;
wire finish_mem;
ex_mem ex_mem1(
    .clk(CLK),
    .finish_alu(finish_alu),
    .control_ex(alu_control),
    .result_ex(result),
    .pc_data_ex(alu_pc),
    .rd_add_ex(alu_rd),
    .rt_data_ex(ori_alu_rt_data),
    .control_mem(control_mem),
    .result_mem(result_mem),
    .pc_data_mem(pc_data_mem),
    .rt_data_mem(rt_data_mem),
    .rd_add_mem(rd_add_mem),
    .finish_mem(finish_mem)
);
wire [31:0] writeback_reg_data;
wire writeback_enable_1;
wire [4:0] wirteback_reg_address;
wire finish_main;
Mainmemory Mainmemory1(
    .finish_mem(finish_mem),
    .control_mem(control_mem),
    .result_mem(result_mem),
    .rd_add_mem(rd_add_mem),
    .rt_data_mem(rt_data_mem),
    .writeback_reg_data(writeback_reg_data),
    .writeback_enable(writeback_enable_1),
    .wirteback_reg_address(wirteback_reg_address),
    .finish_main(finish_main)
);

mem_wb mem_wb1(
    .clk(CLK),

    .finish_main(finish_main),
    .writeback_reg_data_mem(writeback_reg_data),
    .writeback_enable_mem(writeback_enable_1),
    .wirteback_reg_address_mem( wirteback_reg_address),
    .writeback_reg_data_wb(rd_data),
    .wirteback_reg_address_wb(rd_wb),
    .writeback_enable_wb(writeback_enable)
    
);

hazard hazard1(
    .control_alu(control_ex),
    .alu_op_ctr(alu_op_ctr),
    .alu_func_ctr(alu_func_ctr),
    .rs_add_ctr(rs_add_ctr),
    .rt_add_ctr(rt_add_ctr),
    .rs_add_ex(rs_add_ex),
    .rt_add_ex(rt_add_ex),
    .rd_add_alu(alu_rd),
    .rd_add_mem(rd_add_mem),
    .rd_add_wb(rd_wb),
    .control_mem(control_mem),
    .writeback_enable_wb(writeback_enable),
    .rd_data_alu(result),
    .rd_data_mem(writeback_reg_data),  //result_mem
    .rd_data_wb(rd_data),
    .switch_rs(switch_rs),
    .switch_rt(switch_rt),
    .new_rs_data(new_rs_data),
    .new_rt_data(new_rt_data),
    .branch_rs(branch_rs),
    .branch_rt(branch_rt),
    .branch_rs_data(branch_rs_data),
    .branch_rt_data(branch_rt_data),
    .stall(stall),
    .change(change)
);
endmodule