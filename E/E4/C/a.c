 
 #include <stdio.h>
 int main() {
  long long  sum = 0;
  long long  i = 1;
  do {
    sum = sum + i;
    i = i + 1;
   } while (i <= 5000000000);
   printf("sum = %lld\n", sum);
  return 0;
}