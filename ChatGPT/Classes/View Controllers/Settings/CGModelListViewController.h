//
//  CGModelListViewController.h
//  ChatGPT
//
//  Created for dynamic model selection (OpenAI & OpenWebUI).
//

#import <UIKit/UIKit.h>
#import "CGAPIHelper.h"

@interface CGModelListViewController : UITableViewController <UISearchBarDelegate, UIAlertViewDelegate>

@property (nonatomic, assign) CGAPIProviderType provider;

- (instancetype)initWithProvider:(CGAPIProviderType)provider;

@end
