#import "PrivateFPSOverride.h"

#import <Foundation/Foundation.h>
#import <WebKit/WebKit.h>
#import <objc/message.h>
#import <objc/runtime.h>

static void FPSWriteMessage(char *buffer, size_t capacity, NSString *message)
{
    if (!buffer || !capacity)
        return;
    const char *utf8 = message.UTF8String ?: "unknown";
    snprintf(buffer, capacity, "%s", utf8);
}

bool FPSSetPreferPageRenderingUpdatesNear60(void *webViewPointer,
                                            bool enabled,
                                            char *message,
                                            size_t messageCapacity)
{
    // Keep every private selector confined to this file.
    WKWebView *webView = (__bridge WKWebView *)webViewPointer;
    Class preferencesClass = NSClassFromString(@"WKPreferences");
    SEL featuresSelector = sel_registerName("_features");
    SEL setterSelector = sel_registerName("_setEnabled:forFeature:");
    SEL keySelector = sel_registerName("key");

    if (!webView || !preferencesClass || ![preferencesClass respondsToSelector:featuresSelector]) {
        FPSWriteMessage(message, messageCapacity, @"private _features SPI unavailable");
        return false;
    }

    typedef id (*SendObject)(id, SEL);
    typedef void (*SendBoolObject)(id, SEL, BOOL, id);
    SendObject sendObject = (SendObject)objc_msgSend;
    SendBoolObject sendBoolObject = (SendBoolObject)objc_msgSend;

    NSArray *features = sendObject(preferencesClass, featuresSelector);
    WKPreferences *preferences = webView.configuration.preferences;
    if (![preferences respondsToSelector:setterSelector]) {
        FPSWriteMessage(message, messageCapacity, @"private preference setter unavailable");
        return false;
    }

    NSString *target = @"PreferPageRenderingUpdatesNear60FPSEnabled";
    for (id feature in features) {
        if (![feature respondsToSelector:keySelector])
            continue;
        NSString *key = sendObject(feature, keySelector);
        if ([key isEqualToString:target]) {
            sendBoolObject(preferences, setterSelector, enabled, feature);
            NSString *state = enabled ? @"ON (near-60 preferred)" : @"OFF (native-rate requested)";
            FPSWriteMessage(message, messageCapacity,
                            [NSString stringWithFormat:@"private flag applied: %@", state]);
            return true;
        }
    }

    FPSWriteMessage(message, messageCapacity, @"private feature key not found");
    return false;
}
