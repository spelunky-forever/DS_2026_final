onerror {quit -code 1}
onbreak {quit -code 1}
if {![file isdirectory work]} {vlib work}
vlog game.v pulse.v
vlog -sv tb.sv
vsim -onfinish stop work.tb
run 100 us
if {[examine -radix unsigned sim:/tb/passed] != 1} {quit -code 1}
quit -code 0
