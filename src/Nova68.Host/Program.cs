using Nova68.Host;

// Usage: Nova68.Host [--rom file.rom] [program.n68 | source.s]
// The program's folder is mounted as a drive and the program is started by the ROM.
// A source file (.s or .bas) is assembled or compiled first, to a .n68 next to it.
// Without --rom the built-in system ROM is used. F12 resets; Cmd+Q (Ctrl+Q) or closing the window quits.
return MachineRunner.Run(args);
