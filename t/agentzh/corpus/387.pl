use List::Util (); BEGIN { *utf8::zz = \&List::Util::max } print defined &utf8::zz ? 1 : 0, defined &B::OP::name ? 1 : 0, defined &FileHandle::flush ? 1 : 0, "\n";
