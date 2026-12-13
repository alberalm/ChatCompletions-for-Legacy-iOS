//
//  CGWelcomeController.m
//  ChatGPT
//
//  Created by XML on 27/02/25.
//  Copyright (c) 2025 XML. All rights reserved.
//

#import "CGWelcomeController.h"
#import "CGSettingsViewController.h"

@interface CGWelcomeController ()

@property (nonatomic, assign) BOOL hasAnimatedIntro;

@end

@implementation CGWelcomeController

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)toInterfaceOrientation {
    if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) {
        return YES;
    }
    return (toInterfaceOrientation == UIInterfaceOrientationPortrait || toInterfaceOrientation == UIInterfaceOrientationPortraitUpsideDown);
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if(VERSION_MIN(@"7.0")) {
        
    } else {
        NSDictionary *titleTextAttributes = @{
                                              UITextAttributeTextColor: [UIColor colorWithRed:74/255.0 green:125/255.0 blue:112/255.0 alpha:1.0],
                                              UITextAttributeTextShadowOffset: [NSValue valueWithUIOffset:UIOffsetMake(0, 1)],
                                              UITextAttributeTextShadowColor: [UIColor whiteColor]
                                              };
        [self.navigationController.navigationBar setTitleTextAttributes:titleTextAttributes];

    }
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"firstLaunch"]) {
        [self dismissViewControllerAnimated:YES completion:nil];
    }
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    
    if(VERSION_MIN(@"7.0")) {
        self.tableView.backgroundColor = [UIColor colorWithWhite:0.98 alpha:1.0];
        self.mainView.backgroundColor = [UIColor colorWithWhite:0.98 alpha:1.0];
        
        self.secondaryView1.backgroundColor = [UIColor colorWithWhite:0.98 alpha:1.0];
        self.secondaryView2.backgroundColor = [UIColor colorWithWhite:0.98 alpha:1.0];
        self.secondaryView3.backgroundColor = [UIColor colorWithWhite:0.98 alpha:1.0];
        
        self.separator1.hidden = YES;
        self.separator3.hidden = YES;
        self.separator2.hidden = YES;
        self.separator4.hidden = YES;
        
        self.head1.shadowColor = nil;
        self.head2.shadowColor = nil;
        self.head3.shadowColor = nil;
        self.head4.shadowColor = nil;
        self.realWELSlideLabel.shadowColor = nil;
        
        self.inputFieldBackground.image = [UIImage imageNamed:@"iOS7KIF"];
        self.SCTImage.image = [UIImage imageNamed:@"iOS7SCT"];
        self.realWELSlideIcon.image = [UIImage imageNamed:@"iOS7WEL"];

    } else {
        [self.navigationController.navigationBar setBackgroundImage:[[UIImage imageNamed:@"bar-BG"] resizableImageWithCapInsets:UIEdgeInsetsMake(0.0f, 1.0f, 0.0f, 1.0f)] forBarMetrics:UIBarMetricsDefault];
        self.i7sep1.hidden = YES;
        self.i7sep2.hidden = YES;
        self.i7sep3.hidden = YES;
        self.i7sep4.hidden = YES;
    }
    self.authenticated = NO;
    self.WLBoxView.alpha = 0.0;
    self.KeyInputField.delegate = self;
    
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(endOOBE:) name:@"LOG-IN VALID" object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(abruptFailure:) name:@"LOG-IN FAILURE" object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(keyboardWillShow:) name:UIKeyboardWillShowNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(keyboardWillHide:) name:UIKeyboardWillHideNotification object:nil];

    UIBarButtonItem *settingsButton = [[UIBarButtonItem alloc] initWithTitle:@"Settings"
                                                                       style:UIBarButtonItemStyleBordered
                                                                      target:self
                                                                      action:@selector(openSettings:)];
    if (!VERSION_MIN(@"7.0")) {
        [settingsButton setBackgroundImage:[UIImage imageNamed:@"BarButton"] forState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
        [settingsButton setBackgroundImage:[UIImage imageNamed:@"BarButtonPressed"] forState:UIControlStateSelected barMetrics:UIBarMetricsDefault];
    }
    self.navigationItem.rightBarButtonItem = settingsButton;
    // Do any additional setup after loading the view.
}

- (void)openSettings:(id)sender {
    [self.KeyInputField resignFirstResponder];
    CGSettingsViewController *settingsVC = [[CGSettingsViewController alloc] init];
    settingsVC.launchedFromOnboarding = YES;
    [self.navigationController pushViewController:settingsVC animated:YES];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self layoutCenteredContent];
}

- (void)layoutCenteredContent {
    CGFloat headerWidth = self.tableView.bounds.size.width;
    if (headerWidth <= 0.0f) {
        return;
    }
    CGRect mainFrame = self.mainView.frame;
    if (fabs(mainFrame.size.width - headerWidth) > 0.5f) {
        mainFrame.size.width = headerWidth;
        self.mainView.frame = mainFrame;
        self.tableView.tableHeaderView = self.mainView;
    }

    CGFloat columnWidth = self.WLBoxView.frame.size.width;
    CGFloat columnX = floorf((headerWidth - columnWidth) * 0.5f);

    CGRect boxFrame = self.WLBoxView.frame;
    boxFrame.origin.x = columnX;
    self.WLBoxView.frame = boxFrame;

    CGRect sec1Frame = self.secondaryView1.frame;
    sec1Frame.origin.x = columnX + 17.0f;
    self.secondaryView1.frame = sec1Frame;

    CGRect sec2Frame = self.secondaryView2.frame;
    sec2Frame.origin.x = self.hasAnimatedIntro ? (columnX - 60.0f) : columnX;
    self.secondaryView2.frame = sec2Frame;
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self layoutCenteredContent];
    [self bringIntroductionInShape];
}
- (void)bringIntroductionInShape {
    if (self.hasAnimatedIntro) {
        return;
    }
    self.hasAnimatedIntro = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        CGRect SiCurrentFrame = self.slideicon.frame;
        CGRect SiFinalFrame = CGRectOffset(SiCurrentFrame, -60, 0);
        
        CGRect SLCurrentFrame = self.slideLabel.frame;
        CGRect SLFinalFrame = CGRectOffset(SLCurrentFrame, 130, 0);
        [UIView animateWithDuration:0.75 animations:^{
            self.WLBoxView.alpha = 1.0;
            self.slideicon.frame = SiFinalFrame;
            self.slideLabel.frame = SLFinalFrame;
        }];
    });
    CABasicAnimation *rocking = [CABasicAnimation animationWithKeyPath:@"transform.rotation"];
    rocking.fromValue = @(-M_PI / 16);
    rocking.toValue = @(M_PI / 16);
    rocking.duration = 1.5;
    rocking.autoreverses = YES;
    rocking.repeatCount = INFINITY;
    rocking.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut]; // Smooth motion
    
    [self.SCThumbnailView.layer addAnimation:rocking forKey:@"rockingAnimation"];
    [self.CONVThumbnailView.layer addAnimation:rocking forKey:@"rockingAnimation"];
    [self.pickThumbnailView.layer addAnimation:rocking forKey:@"rockingAnimation"];
}

//hmm

- (void)endOOBE:(NSNotification *)notification {
    [SVProgressHUD dismiss];
    [[NSUserDefaults standardUserDefaults] setBool:YES forKey:@"firstLaunch"];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [self dismissViewControllerAnimated:YES completion:nil];
        NSString *statusMessage = [NSString stringWithFormat:@"Logged in as %@.",[[NSUserDefaults standardUserDefaults] objectForKey:@"username"]];
        [SVProgressHUD showSuccessWithStatus:statusMessage];
    });
}

- (void)keyboardWillShow:(NSNotification *)notification {
    CGRect keyboardFrame = [[notification.userInfo objectForKey:UIKeyboardFrameEndUserInfoKey] CGRectValue];
    CGFloat overlap = 0.0f;
    if (self.view.window) {
        CGRect converted = [self.view convertRect:keyboardFrame fromView:nil];
        if (CGRectGetMaxY(converted) >= CGRectGetMaxY(self.view.bounds) - 1.0f) {
            overlap = MAX(0.0f, CGRectGetMaxY(self.view.bounds) - CGRectGetMinY(converted));
        }
    } else {
        overlap = keyboardFrame.size.height;
    }
    UIEdgeInsets insets = self.tableView.contentInset;
    insets.bottom = overlap;
    self.tableView.contentInset = insets;
    self.tableView.scrollIndicatorInsets = insets;
}

- (void)keyboardWillHide:(NSNotification *)notification {
    UIEdgeInsets insets = self.tableView.contentInset;
    insets.bottom = 0.0f;
    self.tableView.contentInset = insets;
    self.tableView.scrollIndicatorInsets = insets;
}

- (void)abruptFailure:(NSNotification *)notification {
    [SVProgressHUD dismiss];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [SVProgressHUD showErrorWithStatus:@"An error occured. Please retry."];
    });
}
- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    // Perform actions when the return key is pressed, like resigning the first responder status
    [self.KeyInputField resignFirstResponder];  // Dismiss the keyboard
    [SVProgressHUD showWithStatus:@"Logging in..." maskType:SVProgressHUDMaskTypeGradient];
    [CGAPIHelper logInUserwithKey:self.KeyInputField.text];
    return YES;
}





@end
