WIN int __stdcall BCryptOpenAlgorithmProvider(void **,const W *,const W *,U);
WIN int __stdcall BCryptCreateHash(void *,void **,Byte *,U,Byte *,U,U);
WIN int __stdcall BCryptHashData(void *,Byte *,U,U);
WIN int __stdcall BCryptFinishHash(void *,Byte *,U,U);
WIN int __stdcall BCryptDestroyHash(void *);
WIN int __stdcall BCryptCloseAlgorithmProvider(void *,U);
