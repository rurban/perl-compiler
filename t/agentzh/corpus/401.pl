BEGIN { $0 = "renamed" } use POSIX (); BEGIN { *FileHandle::zz = \&POSIX::floor } print defined &FileHandle::zz ? 1 : 0, "\n";
