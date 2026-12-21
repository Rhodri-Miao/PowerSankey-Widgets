#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// A minimal, numeric snapshot. No device identifiers or adapter details leave the sampler.
NSDictionary<NSString *, NSNumber *> *PSRead(void);
void PSReset(void);
void PSListen(void);
NSDictionary<NSString *, NSNumber *> *PSRequest(void);
NS_ASSUME_NONNULL_END
