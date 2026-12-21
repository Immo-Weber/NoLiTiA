To install the NoLiTiA Toolbox copy the complete folder onto your computer and run the install_nolitia.m script.
The portable neighbour search runs without a compiled extension. For optional acceleration
run mex -outdir related/core related/core/nta_neighsearch.c from the toolbox root.
Remove a previous nta_neighsearch.mexw64 when upgrading in place.
See MATLAB_CORRECTIONS.md for changed numerical conventions and regression tests.
