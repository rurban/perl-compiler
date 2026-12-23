{ package Some;
  sub Is_q { sprintf '%x', ord 'q' }
  use charnames ":alias" => { EVIL => 0x61 };
  our $r = qr'\N{EVIL}\p{Is_q}';
}
print "aq" =~ $Some::r ? "nest-ok" : "nest-no"
