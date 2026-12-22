create_clock -period 20.000 [get_ports MAX10_CLK1_50]
set_false_path -from [get_ports {KEY[*] SW[*]}]
derive_clock_uncertainty
