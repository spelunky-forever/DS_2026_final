onerror {quit -code 1}
onbreak {quit -code 1}
if {![file isdirectory work]} {vlib work}
vlog game.v
vlog -sv tb_notes.sv
vsim -onfinish stop work.tb_notes
run 100 us
if {[examine -radix unsigned sim:/tb_notes/passed] != 1} {quit -code 1}
quit -code 0
