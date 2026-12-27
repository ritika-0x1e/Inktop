/* How Inktop's SSH server is built: the original Dropbear, with these choices. Used for the Kindle and for the tests on a laptop. */
#define INETD_MODE 0                       /* it only runs by itself, never started by another service */
#define DROPBEAR_SVR_PASSWORD_AUTH 0       /* no password login: the code for it is not in the program at all */
