#ifndef PrivateFPSOverride_h
#define PrivateFPSOverride_h

#include <stdbool.h>
#include <stddef.h>

// Private WebKit SPI. Development diagnostics only; not App-Store-safe.
bool FPSSetPreferPageRenderingUpdatesNear60(void *webView,
                                            bool enabled,
                                            char *message,
                                            size_t messageCapacity);

#endif
