CONFIG ?= DebugWin32
MSBUILD ?= msbuild
SOLUTION := ../../MonoDevelop.sln
FLAGS := /p:Configuration=$(CONFIG) "/p:Platform=Any CPU" $(ARGS)

all:
	$(MSBUILD) $(SOLUTION) /restore $(FLAGS)

clean:
	$(MSBUILD) $(SOLUTION) /t:Clean $(FLAGS)

restore:
	$(MSBUILD) $(SOLUTION) /t:Restore $(FLAGS)

.PHONY: all clean restore
