my $regex; { package Some; sub Is_q { sprintf '%x', ord 'q' }
$regex = qr/\p{Is_q}/; } print 'q' =~ $regex ? "ok" : "nok"
