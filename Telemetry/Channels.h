// Aggregate channel identifiers and schema adapted from macmon (MIT).
// Copyright (c) 2024 vladkens. See THIRD-PARTY-NOTICES.txt.
// https://github.com/vladkens/macmon/blob/ee660bb486d97f2b7a7a304a827223ebbc4a0227/src/clpc.rs
// These are the macOS 27 entries only. Older systems use named Energy Model channels.
static const struct {
    __unsafe_unretained NSString *driver;
    uint32_t counters[5]; // CPU, GPU, ANE, DRAM, package
} channelMap[] = {
    { @"com.apple.driver.AppleT6000CLPCv3", { 0x47479059, 0x4519bf1e, 0x9aaa17f8, 0xd6ca0cfb, 0x3c7af4b5 } },
    { @"com.apple.driver.AppleT6002CLPC", { 0xb501816b, 0x9e2c3e8b, 0x14d5a574, 0x76704b08, 0xe16c1380 } },
    { @"com.apple.driver.AppleT6020CLPC", { 0xe301cd75, 0x8f34cc7a, 0x7415fb0f, 0x26244bb6, 0x9877104c } },
    { @"com.apple.driver.AppleT6022CLPC", { 0x76f5fd21, 0x90624499, 0x3c097307, 0xe8f2ddf9, 0xef56ddf3 } },
    { @"com.apple.driver.AppleT6030CLPC", { 0xbe03a01a, 0x472d6c9c, 0xb8990c38, 0x23809c0f, 0xd9ac8450 } },
    { @"com.apple.driver.AppleT6031CLPC", { 0xd81e0084, 0x1085f98b, 0x313a3be1, 0x65ff699d, 0xfc3fce99 } },
    { @"com.apple.driver.AppleT6032CLPC", { 0xf4a21308, 0x85e80513, 0x63dc8e25, 0x63dcaae5, 0xfaa8ecc3 } },
    { @"com.apple.driver.AppleT6041CLPC", { 0x263cf1f0, 0x22e4cf59, 0x7849fb5c, 0xfe932624, 0xf70848a3 } },
    { @"com.apple.driver.AppleT6050CLPC", { 0xd3ab60bb, 0x27cd4ce5, 0x8c0f1c59, 0xf3c81737, 0x958cfda5 } },
    { @"com.apple.driver.AppleT6050dCLPC", { 0x18b3010e, 0xedeca11a, 0x188bd883, 0xa33196f9, 0x9ee79a95 } },
    { @"com.apple.driver.AppleT8103CLPCv3", { 0x2cdd31f2, 0x21becf42, 0x0667fb81, 0xc0c20839, 0xd6858d06 } },
    { @"com.apple.driver.AppleT8112CLPC", { 0xb5435137, 0x638d9d52, 0xea089c36, 0x8b6e0faa, 0x824bcad4 } },
    { @"com.apple.driver.AppleT8122CLPC", { 0x54b51c99, 0xce2dd9dc, 0x960afe2f, 0x0b9641d3, 0x9709cb31 } },
    { @"com.apple.driver.AppleT8132CLPC", { 0x4a854d94, 0x3b3e3b79, 0x1ff4a9ec, 0x9a44d225, 0x6ab990d0 } },
    { @"com.apple.driver.AppleT8140CLPC", { 0x9bf54436, 0xef70589c, 0x569d941b, 0x035f5005, 0x7f14616c } },
    { @"com.apple.driver.AppleT8142CLPC", { 0x43708744, 0x6a010933, 0xbc5efdf0, 0xe13633aa, 0xa65ab9a8 } },
    { @"com.apple.driver.AppleT8152CLPC", { 0x485d4bfc, 0x11784654, 0x9380c6bb, 0xe17c13bf, 0xf6ed063b } },
};
