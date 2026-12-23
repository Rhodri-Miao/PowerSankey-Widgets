// Exercise the distribution backend without opening any hardware connections.
#import "../Telemetry/Local.m"
#include <assert.h>

int main(void) {
    @autoreleasepool {
        NSDictionary *parts=@{@"cpu":@2,@"gpu":@1,@"dram":@1,@"ane":@0,@"chip":@6};
        NSDictionary *plug=@{@"plugged":@YES,@"system":@11,@"adapter":@11,@"battery":@0};
        NSDictionary *r=compose(plug,parts,@15,@15,@3,@YES);
        assert([r[@"system"] isEqual:@15] && [r[@"adapter"] isEqual:@15]);
        assert([r[@"other"] isEqual:@6] && [r[@"chipComplete"] boolValue]);
        assert([compose(plug,@{},nil,nil,nil,nil)[@"system"] isEqual:@11]);
        r=compose(@{@"plugged":@YES,@"battery":@(-5)},parts,nil,@15,@3,@YES);
        assert([r[@"system"] isEqual:@20] && [r[@"derived"] boolValue]);
        r=compose(@{@"plugged":@YES,@"battery":@5},parts,nil,@15,@3,@YES);
        assert([r[@"system"] isEqual:@10] && [r[@"other"] isEqual:@1]);
        r=compose(@{@"plugged":@NO,@"battery":@(-12)},@{@"cpu":@4},nil,@15,@1,@NO);
        assert([r[@"system"] isEqual:@12] && !r[@"adapter"]);
        assert([r[@"chip"] isEqual:@4] && ![r[@"chipComplete"] boolValue]);
        r=compose(@{@"plugged":@NO},parts,@5,nil,@2,@YES);
        assert(!r[@"other"] && [r[@"sourceTransition"] boolValue]);
        assert(!compose(@{},@{},nil,nil,nil,nil).count);
        assert(!compose(@{},@{},@(NAN),nil,nil,nil).count);
        assert(!compose(plug,@{},@15,nil,nil,nil)[@"chip"]);
        assert([compose(@{},@{},@25,nil,nil,nil)[@"system"] isEqual:@25]);
        puts("PASS distribution backend, adapter, battery, charging, dual input, transitions, missing sensors and residuals.");
    }
}
