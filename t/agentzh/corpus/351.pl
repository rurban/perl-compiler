sub z { POSIX::ceil(1.5) } BEGIN { require POSIX } package POSIX; sub ceil { "pc" } package main; print z(), " ", POSIX::ceil(1.5), "\n";
