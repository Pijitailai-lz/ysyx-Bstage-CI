all:
	@echo "Write this Makefile by your self."

sim:
	$(call git_commit, "sim RTL") # DO NOT REMOVE THIS LINE!!!
	# 
	verilator -Wall ./npc/test2/top.v ./npc/test2/top_main.cpp --cc --trace --exe --build
	# 运行生成的仿真可执行文件
	./obj_dir/Vtop
	


clean:
	rm -rf obj_dir wave.vcd

	@echo "Simulation completed."


include ../Makefile

