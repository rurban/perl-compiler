use POSIX (); use IO::Handle (); BEGIN { *FileHandle::zz = \&POSIX::floor } print defined &FileHandle::zz ? 1 : 0, defined &FileHandle::autoflush ? 1 : 0, defined &FileHandle::flush ? 1 : 0, "\n";
