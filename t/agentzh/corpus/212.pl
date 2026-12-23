BEGIN { package Carp; use constant CS_UNITCONST => 42; }
print eval q{ defined(&Carp::CS_UNITCONST) ? Carp::CS_UNITCONST() : "gone" };
