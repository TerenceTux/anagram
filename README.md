# Anagram zoeker

Vindt anagrammen van woorden.

## Compileren

Download zig 0.15.2 hier: [ziglang.org/download](https://ziglang.org/download/)

Of met het commando:

```bash
curl https://ziglang.org/download/0.15.2/zig-x86_64-linux-0.15.2.tar.xz -o zig.tar.xz
tar xf zig.tar.xz
rm zig.tar.xz
mv zig-x86_64-linux-0.15.2 zig
```

Vervolgens kun je het programma compileren (met optimalisaties):

```bash
./zig/zig build -Doptimize=ReleaseFast
```


## Uitvoeren

```bash
./zig-out/bin/anagram <bestand>
```

Bijvoorbeeld:

```text
$ ./zig-out/bin/anagram nederlands.txt
>>> anagram
Found:  gaan arm
Found:  gaar man
Found:  gram aan
Found:  aan gram
Found:  arm gaan
Found:  man gaar
>>> 
```
