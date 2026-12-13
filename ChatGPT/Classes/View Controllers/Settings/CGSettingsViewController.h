//
//  CGSettingsViewController.h
//  ChatGPT
//
//  Created for provider & model configuration (OpenAI / OpenWebUI).
//

#import <UIKit/UIKit.h>
#import "CGAPIHelper.h"

@interface CGSettingsViewController : UITableViewController <UITextFieldDelegate, UIAlertViewDelegate>

@property (nonatomic, assign) BOOL launchedFromOnboarding;

@end
