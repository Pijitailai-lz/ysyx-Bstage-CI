all:
	@echo "Write this Makefile by your self."

sim:
	$(call git_commit, "sim RTL") # DO NOT REMOVE THIS LINE!!!
	# 编译时添加--trace-fst参数启用FST支持
	verilator -Wall ./test2/top.v ./test2/top_main.cpp --cc --trace-fst --exe --build \
		#--Mdir ./test2/obj_dir
	# 运行仿真
	./test2/obj_dir/Vtop
	@echo "Simulation completed. FST waveform generated."

clean:
	rm -rf ./test2/obj_dir ./test2/wave.fst

include ../Makefile
