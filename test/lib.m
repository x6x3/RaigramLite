#import "../src/rec.m"
int used(void) { int n = 0; for (int i = 0; i < 4; i++) n += units[i].unit != NULL; return n; }
