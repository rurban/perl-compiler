BEGIN { $_ = 'foo'; }
print defined $_ ? $_ : "undef";
