BEGIN { $^I = ".copy"; }
print defined $^I ? $^I : "undef";
