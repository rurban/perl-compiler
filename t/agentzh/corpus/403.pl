BEGIN { umask 027 } printf "umask %03o\n", umask;
