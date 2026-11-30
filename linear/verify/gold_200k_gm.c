#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include "nw.h"
int main(int c, char **v){ /* gm q.bin r.bin */
  FILE *f=fopen(v[1],"rb"); fseek(f,0,SEEK_END); long m=ftell(f); rewind(f); uint8_t *q=malloc(m); fread(q,1,m,f); fclose(f);
  f=fopen(v[2],"rb"); fseek(f,0,SEEK_END); long n=ftell(f); rewind(f); uint8_t *r=malloc(n); fread(r,1,n,f); fclose(f);
  printf("%d\n",(int)nw_align_ref(q,(int32_t)m,r,(int32_t)n)); return 0; }
