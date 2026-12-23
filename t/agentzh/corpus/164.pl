use feature "lexical_subs", "state"; no warnings;
{
  state sub q1 { qr "aa" }
  package o1 { use overload qr => \&q1 }
  print "aa" =~ bless([], o1::) ? "ok" : "nok";
}
{
  my sub q2 { qr "bb" }
  package o2 { use overload qr => \&q2 }
  print "bb" =~ bless([], o2::) ? "-ok" : "-nok";
}
