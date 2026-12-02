# 非工程模式综合与实现。器件与顶层由 tools/ci-local.sh 传入。
#   vivado -mode batch -source flow/vivado_build.tcl -tclargs <top> <part> <src...>
#
# 云端不跑这个脚本：没有执照，也没有器件库。见 AGENTS.md。

set top  [lindex $argv 0]
set part [lindex $argv 1]
set srcs [lrange $argv 2 end]

if {$top eq "" || $part eq "" || [llength $srcs] == 0} {
    puts "用法：vivado -mode batch -source flow/vivado_build.tcl -tclargs <top> <part> <src...>"
    exit 1
}

file mkdir build

foreach f $srcs {
    if {[string match "*.sv" $f]} {
        read_verilog -sv $f
    } else {
        read_verilog $f
    }
}

if {[llength [glob -nocomplain constraints/*.xdc]] > 0} {
    read_xdc [glob constraints/*.xdc]
}

synth_design -top $top -part $part
opt_design
place_design
route_design

write_checkpoint -force build/post_route.dcp
report_timing_summary -file build/timing.rpt
report_utilization -file build/area.rpt
write_bitstream -force build/$top.bit

puts "VIVADO DONE"
