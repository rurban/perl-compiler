package O::Foo; sub hi { "of" } package Internals::Foo; sub hi { "if" } package B::C; sub bcpkgprobe { "bc" } package B::C::Foo; sub hi { "bf" } package B::CC; sub bcpkgprobe { "cc" } package __ANON__; sub hi { "an" }
package main; print join(" ", O::Foo->hi, Internals::Foo->hi, B::C->bcpkgprobe, B::C::Foo->hi, B::CC->bcpkgprobe, __ANON__->hi, O::Foo::hi()), "\n";
