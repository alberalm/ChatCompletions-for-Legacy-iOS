//
//  CGChatViewController.m
//  ChatGPT
//
//  Created by XML on 1/13/25.
//  Copyright (c) 2025 XML. All rights reserved.
//

#import "CGChatViewController.h"
#import "CGSettingsViewController.h"

@interface CGChatViewController ()

@property (nonatomic, strong) UIBarButtonItem *webSearchBarButtonItem;
@property (nonatomic, strong) UIButton *webSearchPillButton;
@property (nonatomic, assign) CGFloat lastChatTableWidth;
@property (nonatomic, assign) CGFloat currentKeyboardHeight;
@property (nonatomic, assign) NSInteger selectedMessageIndex;

@end

@implementation CGChatViewController

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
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
    [self updateNavigationBarButtons];
    [self updateLeftNavigationItemForOrientation:[UIApplication sharedApplication].statusBarOrientation];
}

- (BOOL)shouldAutorotate {
    return YES;
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) {
        return UIInterfaceOrientationMaskAll;
    }
    return UIInterfaceOrientationMaskPortrait | UIInterfaceOrientationMaskPortraitUpsideDown;
}

- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)toInterfaceOrientation {
    if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) {
        return YES;
    }
    return (toInterfaceOrientation == UIInterfaceOrientationPortrait || toInterfaceOrientation == UIInterfaceOrientationPortraitUpsideDown);
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self updateLeftNavigationItemForSize:self.view.bounds.size];
    [self layoutToolbarInputView];
    [self layoutChatViewsForCurrentBounds];
}

- (void)willAnimateRotationToInterfaceOrientation:(UIInterfaceOrientation)toInterfaceOrientation duration:(NSTimeInterval)duration {
    [super willAnimateRotationToInterfaceOrientation:toInterfaceOrientation duration:duration];
    [self updateLeftNavigationItemForOrientation:toInterfaceOrientation];
    [self layoutToolbarInputView];
    [self layoutChatViewsForCurrentBounds];
}

- (void)viewWillTransitionToSize:(CGSize)size withTransitionCoordinator:(id<UIViewControllerTransitionCoordinator>)coordinator {
    [super viewWillTransitionToSize:size withTransitionCoordinator:coordinator];
    [coordinator animateAlongsideTransition:^(id<UIViewControllerTransitionCoordinatorContext> context) {
        [self updateLeftNavigationItemForSize:size];
        [self layoutToolbarInputView];
        [self layoutChatViewsForCurrentBounds];
    } completion:nil];
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(keyboardWillShow:) name:UIKeyboardWillShowNotification object:nil];
	
	[NSNotificationCenter.defaultCenter addObserver:self selector:@selector(keyboardWillHide:) name:UIKeyboardWillHideNotification object:nil];
    
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(handleAIResponse:) name:@"AI RESPONSE" object:nil];
    //[NSNotificationCenter.defaultCenter addObserver:self selector:@selector(handleThinkingStatus:) name:@"THINK STATUS" object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(saveCurrentChat:) name:@"SAVE CHAT" object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(retrieveUserThings:) name:@"KEY IS VALID" object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(cancelLoad) name:@"CANCEL LOAD" object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(updateNavigationBarButtons) name:CGProviderDidChangeNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(updateNavigationBarButtons) name:CGWebSearchDidChangeNotification object:nil];
    self.slideMenuController.bouncing = YES;
    self.slideMenuController.gestureSupport = APLSlideMenuGestureSupportDrag;
    self.slideMenuController.separatorColor = [UIColor grayColor];
    if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) {
        self.slideMenuController.showLeftMenuInLandscape = YES;
    }
    
    self.chatTableView.delegate = self;
    self.chatTableView.dataSource = self;
    UILongPressGestureRecognizer *messageLongPress = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(didLongPressChatMessage:)];
    messageLongPress.minimumPressDuration = 0.5;
    messageLongPress.cancelsTouchesInView = NO;
    [self.chatTableView addGestureRecognizer:messageLongPress];
    [self.chatTableView registerNib:[UINib nibWithNibName:@"CGChatTableCell" bundle:nil] forCellReuseIdentifier:@"Message Cell"];
    [self.chatTableView registerNib:[UINib nibWithNibName:@"CGAuthorChatTableCell" bundle:nil] forCellReuseIdentifier:@"Author Cell"];
    [self.chatTableView registerNib:[UINib nibWithNibName:@"CGImageAttachment" bundle:nil] forCellReuseIdentifier:@"Image Cell"];
    [self.chatTableView registerNib:[UINib nibWithNibName:@"CGAImageAttachment" bundle:nil] forCellReuseIdentifier:@"AImage Cell"];
    self.messages = [NSMutableArray array];
    self.selectedMessageIndex = NSNotFound;
    self.viewingPresentTime = YES;
    self.currentKeyboardHeight = 0.0f;

    [[NSUserDefaults standardUserDefaults] setBool:YES forKey:@"firstLaunch"];
    [[NSUserDefaults standardUserDefaults] setBool:NO forKey:@"aFL"];

    self.attachmentView.hidden = YES;
    self.attachmentImage.image = nil;
    self.attachmentImage.layer.cornerRadius = self.attachmentImage.frame.size.width / 8.0;
    self.attachmentImage.layer.masksToBounds = YES;
    
    if(self.currentConversationID == nil) {
        [self setCurrentConversationUniqueID:nil];
    }
    self.welcomeView.alpha = 0.0;
    self.welcomeView.hidden = YES;
    self.welcomeView = nil;
    
    [CGAPIHelper checkForAppUpdate];
    [self.inputField setDelegate:self];
    [[self.inputView layer] setMasksToBounds:YES];
    
    if(VERSION_MIN(@"7.0")) {
        self.chatTableView.backgroundColor = [UIColor colorWithWhite:0.98 alpha:1.0];
            [[self.inputView layer] setCornerRadius:7.25f];
        self.IVOverlayImage.image = [[UIImage imageNamed:@"iOS7InputOverlay"] resizableImageWithCapInsets:UIEdgeInsetsMake(0.0f, 15.0f, 0.0f, 15.0f)];
        self.inputFieldPlaceholder.textColor = [UIColor colorWithRed:174/255.0 green:174/255.0 blue:174/255.0 alpha:1.0];
        self.inputField.textColor = [UIColor colorWithRed:0/255.0 green:0/255.0 blue:0/255.0 alpha:1.0];
        [self.sendButton setImage:nil];
        //[self.hamburgerButton setImage:[UIImage imageNamed:@"IOS7HamburgerGlyph.png"]];
        [self.hamburgerButton setImage:[[UIImage imageNamed:@"hamburgerButton"] imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal]];
        [self.sendButton setTitle:@"Send"];//iOS7HamburgerGlyph
        self.attachmentMask.image = [UIImage imageNamed:@"iOS7ImageViewOL"];
        
        self.WelcomeImage.image = [UIImage imageNamed:@"iOS7icon"];

        self.LThinkLabel.shadowColor = nil;
        self.LUserLabel.shadowColor = nil;
        self.LAvatar.image = [UIImage imageNamed:@"iOS7AssistantAvatar"];
        
        self.WelcomeHead.shadowColor = nil;

    } else {
        //[self.hamburgerButton setImage:[[UIImage imageNamed:@"IOS7HamburgerGlyph.png"] imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal]];
        [self.navigationController.navigationBar setBackgroundImage:[[UIImage imageNamed:@"bar-BG"] resizableImageWithCapInsets:UIEdgeInsetsMake(0.0f, 1.0f, 0.0f, 1.0f)] forBarMetrics:UIBarMetricsDefault];
        self.IVOverlayImage.image = [[UIImage imageNamed:@"inputOverlay"] resizableImageWithCapInsets:UIEdgeInsetsMake(0.0f, 15.0f, 0.0f, 15.0f)];
        [self.sendButton setBackgroundImage:[UIImage imageNamed:@"SendBarButton"] forState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
        [self.sendButton setBackgroundImage:[UIImage imageNamed:@"SendBarButtonPressed"] forState:UIControlStateSelected barMetrics:UIBarMetricsDefault];
        
        [self.hamburgerButton setBackgroundImage:[UIImage imageNamed:@"BarButton"] forState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
        [self.hamburgerButton setBackgroundImage:[UIImage imageNamed:@"BarButtonPressed"] forState:UIControlStateSelected barMetrics:UIBarMetricsDefault];
        
        [self.topRightButton setBackgroundImage:[UIImage imageNamed:@"BarButton"] forState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
        [self.topRightButton setBackgroundImage:[UIImage imageNamed:@"BarButtonPressed"] forState:UIControlStateSelected barMetrics:UIBarMetricsDefault];
        
        [self.photoButton setBackgroundImage:[UIImage imageNamed:@"BarButton"] forState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
        [self.photoButton setBackgroundImage:[UIImage imageNamed:@"BarButtonPressed"] forState:UIControlStateSelected barMetrics:UIBarMetricsDefault];
        [self.toolbar setBackgroundImage:[[UIImage imageNamed:@"bar-BG"] resizableImageWithCapInsets:UIEdgeInsetsMake(0.0f, 1.0f, 0.0f, 1.0f)] forToolbarPosition:UIToolbarPositionAny barMetrics:UIBarMetricsDefault];
        [[self.inputView layer] setCornerRadius:14.5f];
    }

    self.inputFieldPlaceholder.hidden = NO;
    [self setupWebSearchButton];
    [self updateNavigationBarButtons];
    [self updateLeftNavigationItemForOrientation:[UIApplication sharedApplication].statusBarOrientation];
}

- (void)updateLeftNavigationItemForSize:(CGSize)size {
    BOOL isLandscape = (size.width > size.height);
    if (size.width <= 0.0f || size.height <= 0.0f) {
        isLandscape = UIInterfaceOrientationIsLandscape([UIApplication sharedApplication].statusBarOrientation);
    }
    BOOL hideHamburger = (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad &&
                          self.slideMenuController.isShowLeftMenuInLandscape &&
                          isLandscape);
    self.navigationItem.leftBarButtonItem = hideHamburger ? nil : self.hamburgerButton;
}

- (void)updateLeftNavigationItemForOrientation:(UIInterfaceOrientation)orientation {
    BOOL hideHamburger = (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad &&
                          self.slideMenuController.isShowLeftMenuInLandscape &&
                          UIInterfaceOrientationIsLandscape(orientation));
    self.navigationItem.leftBarButtonItem = hideHamburger ? nil : self.hamburgerButton;
}

- (void)layoutToolbarInputView {
    CGFloat toolbarWidth = self.toolbar.bounds.size.width;
    if (toolbarWidth <= 0.0f || !self.inputView) {
        return;
    }
    CGFloat targetWidth = MAX(206.0f, toolbarWidth - 114.0f);
    CGRect frame = self.inputView.frame;
    if (fabs(frame.size.width - targetWidth) > 0.5f) {
        frame.size.width = targetWidth;
        self.inputView.frame = frame;
        [self.toolbar setNeedsLayout];
    }
}

- (void)layoutChatViewsForCurrentBounds {
    CGFloat toolbarHeight = self.toolbar.frame.size.height;
    CGFloat availableHeight = MAX(0.0f, self.view.bounds.size.height - self.currentKeyboardHeight - toolbarHeight);

    CGRect tableFrame = self.chatTableView.frame;
    if (fabs(tableFrame.origin.y) > 0.5f ||
        fabs(tableFrame.size.width - self.view.bounds.size.width) > 0.5f ||
        fabs(tableFrame.size.height - availableHeight) > 0.5f) {
        tableFrame.origin.y = 0.0f;
        tableFrame.size.width = self.view.bounds.size.width;
        tableFrame.size.height = availableHeight;
        self.chatTableView.frame = tableFrame;
    }

    CGRect toolbarFrame = self.toolbar.frame;
    if (fabs(toolbarFrame.origin.y - availableHeight) > 0.5f ||
        fabs(toolbarFrame.size.width - self.view.bounds.size.width) > 0.5f) {
        toolbarFrame.origin.y = availableHeight;
        toolbarFrame.size.width = self.view.bounds.size.width;
        self.toolbar.frame = toolbarFrame;
    }

    if (fabs(self.lastChatTableWidth - self.chatTableView.bounds.size.width) > 0.5f) {
        self.lastChatTableWidth = self.chatTableView.bounds.size.width;
        [self.chatTableView reloadData];
    }
}

- (void)scrollToBottomAnimated:(BOOL)animated {
    CGFloat maxOffsetY = MAX(0.0f, self.chatTableView.contentSize.height - self.chatTableView.bounds.size.height);
    [self.chatTableView setContentOffset:CGPointMake(0.0f, maxOffsetY) animated:animated];
}

- (void)setupWebSearchButton {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
    button.frame = CGRectMake(0.0f, 0.0f, 44.0f, 26.0f);
    button.titleLabel.font = [UIFont boldSystemFontOfSize:12.0f];
    button.layer.cornerRadius = 6.0f;
    button.layer.masksToBounds = YES;
    button.layer.borderWidth = 1.0f;
    [button setTitle:@"Web" forState:UIControlStateNormal];
    [button addTarget:self action:@selector(toggleWebSearch:) forControlEvents:UIControlEventTouchUpInside];

    self.webSearchPillButton = button;
    self.webSearchBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:button];
}

- (void)updateNavigationBarButtons {
    if (!self.webSearchBarButtonItem) {
        return;
    }
    if (self.LUserLabel) {
        self.LUserLabel.text = [CGAPIHelper providerDisplayName:[CGAPIHelper currentProvider]];
        [self.LUserLabel sizeToFit];
        if (self.LThinkLabel) {
            CGRect thinkFrame = self.LThinkLabel.frame;
            thinkFrame.origin.x = CGRectGetMaxX(self.LUserLabel.frame);
            self.LThinkLabel.frame = thinkFrame;
        }
    }
    if ([CGAPIHelper currentProvider] == CGAPIProviderOpenWebUI) {
        BOOL enabled = [CGAPIHelper isOpenWebUIWebSearchEnabled];
        UIColor *accent = [UIColor colorWithRed:74/255.0 green:125/255.0 blue:112/255.0 alpha:1.0];
        if (enabled) {
            self.webSearchPillButton.backgroundColor = accent;
            [self.webSearchPillButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
            self.webSearchPillButton.layer.borderColor = accent.CGColor;
        } else {
            self.webSearchPillButton.backgroundColor = [UIColor clearColor];
            [self.webSearchPillButton setTitleColor:accent forState:UIControlStateNormal];
            self.webSearchPillButton.layer.borderColor = [UIColor colorWithRed:74/255.0 green:125/255.0 blue:112/255.0 alpha:0.6].CGColor;
        }
        if (self.topRightButton) {
            self.navigationItem.rightBarButtonItems = @[self.topRightButton, self.webSearchBarButtonItem];
        } else {
            self.navigationItem.rightBarButtonItems = @[self.webSearchBarButtonItem];
        }
    } else {
        self.navigationItem.rightBarButtonItems = self.topRightButton ? @[self.topRightButton] : nil;
    }
}

- (void)toggleWebSearch:(id)sender {
    BOOL nextState = ![CGAPIHelper isOpenWebUIWebSearchEnabled];
    [CGAPIHelper setOpenWebUIWebSearchEnabled:nextState];
    [self updateNavigationBarButtons];
}

- (void)handleAIResponse:(NSNotification *)notification {
    CGMessage *Response = notification.object;
    [self slideUpTypeView];
    [self.messages addObject:Response];
    [self.chatTableView reloadData];
    [self saveCurrentChat:nil];
    [NSNotificationCenter.defaultCenter postNotificationName:@"RE-CHECK CONVOS" object:nil];
    if(self.viewingPresentTime)
        [self scrollToBottomAnimated:YES];
    
    if (self.messages.count >= 5 && self.messages.count <= 17) {
        if(self.done == NO)
            [self invokeTitleChange];
    }

}

- (void)retrieveUserThings:(NSNotification *)notification {

}
- (void)saveCurrentChat:(NSNotification *)notification {
    if (self.messages.count > 0) {
        [CGAPIHelper saveConversationWithArray:self.messages withID:self.currentConversationID withTitle:self.navigationItem.title];
    }
}

- (void)cancelLoad {
    [self slideUpTypeView];
}
- (void)prepareFirstLaunch {
    [[NSUserDefaults standardUserDefaults] setBool:YES forKey:@"firstLaunch"];
    [[NSUserDefaults standardUserDefaults] setBool:NO forKey:@"aFL"];
}
- (void)loadChat:(NSMutableArray *)messages withUUID:(NSString *)uuid {
    self.messages = nil;
    self.messages = messages;
    
    [[NSUserDefaults standardUserDefaults] setBool:NO forKey:@"aFL"];
    self.welcomeView.alpha = 0.0; // Fade out
    self.welcomeView = nil; // Release reference
    
    if(messages.count < 6)
        self.done = NO;
    [self setCurrentConversationUniqueID:uuid];
    [self.chatTableView reloadData];
}

- (void)tappedImage:(UITapGestureRecognizer *)gesture {
    UIView *view = gesture.view;
    while (view && ![view isKindOfClass:[UITableViewCell class]]) {
        view = view.superview;
    }
    if ([view respondsToSelector:@selector(thumbnail)]) {
        UIImage *selectedImage = [(CGImageAttachment *)view thumbnail].image;
        if (selectedImage) {
            self.selectedImage = selectedImage;
            [self performSegueWithIdentifier:@"to Viewer" sender:self];
        }
    }
}



- (void)startNewConversation {
    
    [self.inputField resignFirstResponder];
    self.inputField.text = @"";
    
    if (self.typeView.frame.origin.y > -self.typeView.frame.size.height) {
        [self slideUpTypeView];
    }
    [[NSUserDefaults standardUserDefaults] setBool:NO forKey:@"aFL"];
    self.welcomeView.alpha = 0.0; // Fade out
    self.welcomeView = nil; // Release reference
    
    
   
    [self setCurrentConversationUniqueID:nil];
    self.messages = NSMutableArray.new;
    self.viewingPresentTime = YES;
    [self.chatTableView reloadData];
    self.done = NO;
}

- (void)displayWelcomeLaunchView {
    // Welcome overlay removed.
}

- (void)textViewDidBeginEditing:(UITextView *)textView {
    return;
}


- (UIImage *)scaledImageForUpload:(UIImage *)image maxDimension:(CGFloat)maxDimension {
    CGSize size = image.size;
    CGFloat longest = MAX(size.width, size.height);
    if (longest <= maxDimension || longest <= 0.0f) {
        return image;
    }
    CGFloat scale = maxDimension / longest;
    CGSize targetSize = CGSizeMake(floorf(size.width * scale), floorf(size.height * scale));
    UIGraphicsBeginImageContextWithOptions(targetSize, NO, 1.0f);
    [image drawInRect:CGRectMake(0.0f, 0.0f, targetSize.width, targetSize.height)];
    UIImage *scaled = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return scaled ?: image;
}

- (BOOL)promptRequestsImageGeneration:(NSString *)text {
    text = text ?: @"";
    NSRegularExpression *regex = [NSRegularExpression regularExpressionWithPattern:@"\\b(draw|illustrate|generate an image|generate an|generate me an image|image of|create a picture of|show me an image of)\\b"
                                                                           options:NSRegularExpressionCaseInsensitive
                                                                             error:nil];
    NSRange range = NSMakeRange(0, text.length);
    return [regex numberOfMatchesInString:text options:0 range:range] > 0;
}

- (IBAction)send:(id)sender {
    NSString *trimmedText = [self.inputField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    UIImage *attachedImage = self.attachmentImage.image;
    BOOL requestsImageGeneration = [self promptRequestsImageGeneration:trimmedText];
    
    
    //now for ruling out
    if (trimmedText.length == 0 && attachedImage == nil) {
        [self.inputField resignFirstResponder];
        return;
    }
    
    CGMessage *ownMessage = CGMessage.new;
    
    NSString *username = [[NSUserDefaults standardUserDefaults] objectForKey:@"username"];
    NSString *docsDirectory = [CGAPIHelper documentsDirectory];
    NSString *filePath = [docsDirectory stringByAppendingPathComponent:@"avatar.png"];
    UIImage *image = [UIImage imageWithContentsOfFile:filePath];
    
    ownMessage.author = (username.length >= 3) ? username : @"You";
    if(VERSION_MIN(@"7.0")) {
        ownMessage.avatar = image ?: [UIImage imageNamed:@"iOS7DefaultUserAvatar"];
    } else {
        ownMessage.avatar = image ?: [UIImage imageNamed:@"defaultUserAvatar"];
    }
    ownMessage.role = @"user";
    ownMessage.content = trimmedText;
    ownMessage.type = 1; // User message type
    ownMessage.imageHash = nil;
    ownMessage.imageAttachment = nil;
    

    if (attachedImage != nil) {
        UIImage *scaledImage = [self scaledImageForUpload:attachedImage maxDimension:1024.0f];
        NSData *imageData = UIImageJPEGRepresentation(scaledImage, 0.85f);
        if (!imageData) {
            [CGAPIHelper alert:@"Image Error" withMessage:@"The selected image could not be prepared for sending. Please choose another image."];
            return;
        }
        ownMessage.imageAttachment = attachedImage;
        ownMessage.imageHash = [imageData base64EncodedString];
    }
    
    ownMessage.contentHeight = (int)[self heightForMessage:ownMessage inTableView:self.chatTableView];
    
    [self.messages addObject:ownMessage];
    [self.chatTableView reloadData];
    
    if (requestsImageGeneration && attachedImage == nil) {
        // Route to image generation API (e.g., DALL·E)
        [CGAPICommunicator createImageGenerationWithContent:trimmedText];
    } else {
        [CGAPICommunicator createChatCompletionwithContent:self.messages];
    }
    
    self.inputField.text = @"";
    self.inputFieldPlaceholder.hidden = NO;
    [self removeAttachment];
    [self slideDownTypeView];
    self.attachmentImage.image = nil;
    
    if (self.viewingPresentTime) {
        [self scrollToBottomAnimated:YES];
    }
}


- (void)presentPhotoLibraryPickerFromBarButtonItem:(UIBarButtonItem *)barButtonItem {
    if (![UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypePhotoLibrary]) {
        [CGAPIHelper alert:@"Photos Unavailable" withMessage:@"The photo library is not available on this device."];
        return;
    }
    UIImagePickerController *picker = [[UIImagePickerController alloc] init];
    picker.sourceType = UIImagePickerControllerSourceTypePhotoLibrary;
    picker.delegate = self;

    if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) {
        if (self.imagePopoverController && self.imagePopoverController.isPopoverVisible) {
            [self.imagePopoverController dismissPopoverAnimated:NO];
        }
        UIPopoverController *popoverController = [[UIPopoverController alloc] initWithContentViewController:picker];
        popoverController.delegate = self;
        self.imagePopoverController = popoverController;
        UIBarButtonItem *anchorItem = [barButtonItem isKindOfClass:[UIBarButtonItem class]] ? barButtonItem : self.photoButton;
        if (anchorItem) {
            [popoverController presentPopoverFromBarButtonItem:anchorItem
                                      permittedArrowDirections:UIPopoverArrowDirectionAny
                                                      animated:YES];
        } else {
            [popoverController presentPopoverFromRect:self.toolbar.frame
                                               inView:self.view
                             permittedArrowDirections:UIPopoverArrowDirectionAny
                                             animated:YES];
        }
    } else {
        [self presentViewController:picker animated:YES completion:nil];
    }
}

- (IBAction)camera:(id)sender {
    [self.inputField resignFirstResponder];
    if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad &&
        self.imagePopoverController &&
        self.imagePopoverController.isPopoverVisible) {
        [self.imagePopoverController dismissPopoverAnimated:YES];
        self.imagePopoverController = nil;
        return;
    }

    if ([UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypeCamera]) {
        UIActionSheet *imageSourceActionSheet = [[UIActionSheet alloc] initWithTitle:nil
                                                                            delegate:self
                                                                   cancelButtonTitle:@"Cancel"
                                                              destructiveButtonTitle:nil
                                                                   otherButtonTitles:@"Take Photo or Video", @"Choose Existing", nil];
        [imageSourceActionSheet setTag:1];
        if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) {
            UIBarButtonItem *anchorItem = [sender isKindOfClass:[UIBarButtonItem class]] ? (UIBarButtonItem *)sender : self.photoButton;
            if (anchorItem) {
                [imageSourceActionSheet showFromBarButtonItem:anchorItem animated:YES];
            } else {
                [imageSourceActionSheet showInView:self.view];
            }
        } else {
            [imageSourceActionSheet showInView:self.view];
        }
    } else {
        [self presentPhotoLibraryPickerFromBarButtonItem:[sender isKindOfClass:[UIBarButtonItem class]] ? (UIBarButtonItem *)sender : self.photoButton];
    }
}

- (IBAction)showSidebar:(id)sender {
    //[[UIApplication sharedApplication] setStatusBarStyle:UIStatusBarStyleDefault animated:YES];
    [self.slideMenuController showLeftMenu:YES];

}

- (IBAction)openSettings:(id)sender {
    [self.inputField resignFirstResponder];
    CGSettingsViewController *settingsVC = [[CGSettingsViewController alloc] init];
    [self.navigationController pushViewController:settingsVC animated:YES];
}


- (void)actionSheet:(UIActionSheet *)popup didDismissWithButtonIndex:(NSInteger)buttonIndex {
    if ([popup tag] == 1) { // Image Source selection
        if (buttonIndex == popup.firstOtherButtonIndex) {
            if ([UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypeCamera]) {
                UIImagePickerController *picker = [[UIImagePickerController alloc] init];
                picker.delegate = self;
                picker.sourceType = UIImagePickerControllerSourceTypeCamera;
                picker.modalPresentationStyle = UIModalPresentationFullScreen;
                [self presentViewController:picker animated:YES completion:nil];
            }
        } else if (buttonIndex == popup.firstOtherButtonIndex + 1) {
            [self presentPhotoLibraryPickerFromBarButtonItem:self.photoButton];
        }
    }
}

- (void)dismissActiveImagePicker:(UIImagePickerController *)picker {
    if (self.imagePopoverController) {
        [self.imagePopoverController dismissPopoverAnimated:YES];
        self.imagePopoverController = nil;
    } else {
        [picker dismissViewControllerAnimated:YES completion:nil];
    }
}

- (void)popoverControllerDidDismissPopover:(UIPopoverController *)popoverController {
    if (popoverController == self.imagePopoverController) {
        self.imagePopoverController = nil;
    }
}

- (void)imagePickerControllerDidCancel:(UIImagePickerController *)picker {
    [self dismissActiveImagePicker:picker];
}

- (void)imagePickerController:(UIImagePickerController *)picker didFinishPickingMediaWithInfo:(NSDictionary *)info {
    [self dismissActiveImagePicker:picker];
    
    UIImage *originalImage = [info[UIImagePickerControllerEditedImage] isKindOfClass:[UIImage class]]
        ? info[UIImagePickerControllerEditedImage]
        : info[UIImagePickerControllerOriginalImage];
    if (![originalImage isKindOfClass:[UIImage class]]) {
        [CGAPIHelper alert:@"Image Error" withMessage:@"The selected item did not contain a usable image. Please try another photo."];
        return;
    }
    
    self.attachmentImage.image = originalImage;
    self.attachmentView.hidden = NO;
    [UIView animateWithDuration:0.33 animations:^{
        self.attachmentView.alpha = 1.0;
    } completion:^(BOOL finished) {
    }];
}

- (IBAction)didTapAttachment:(id)sender {
    [self.attachmentView becomeFirstResponder];

    UIMenuItem *option1 = [[UIMenuItem alloc] initWithTitle:@"View" action:@selector(viewAttachment)];
    UIMenuItem *option2 = [[UIMenuItem alloc] initWithTitle:@"Remove" action:@selector(removeAttachment)];
    
    UIMenuController *menuController = [UIMenuController sharedMenuController];
    [menuController setMenuItems:@[option1, option2]];
    
    UIView *senderView = self.attachmentView;
    if (senderView.superview) {
        [menuController setTargetRect:senderView.frame inView:senderView.superview];
        [menuController setMenuVisible:YES animated:YES];
    }
}

- (void)viewAttachment {
    if(self.attachmentImage.image != nil)
        [self performSegueWithIdentifier:@"to Viewer" sender:self];
}

- (void)removeAttachment {
    [UIView animateWithDuration:0.33 animations:^{
        self.attachmentView.alpha = 0.0;
    } completion:^(BOOL finished) {
        if (finished) {
            self.attachmentView.hidden = YES;
            self.attachmentImage.image = nil;
        }
    }];
}

- (void)setCurrentConversationUniqueID:(NSString *)ConversationID {
    if(ConversationID != nil) {
        self.currentConversationID = ConversationID;
    } else {
        NSString *randomID = [[NSUUID UUID] UUIDString];
        //New conversation huh?
        self.currentConversationID = randomID;
    }
}

#pragma mark anims
- (void)slideDownTypeView {
    CGRect finalFrame = self.typeView.frame;
    finalFrame.origin.y = 0.0f;
    [UIView animateWithDuration:0.25 animations:^{
        self.typeView.frame = finalFrame;
    }];
}

- (void)slideUpTypeView {
    CGRect finalFrame = self.typeView.frame;
    finalFrame.origin.y = -finalFrame.size.height;
    [UIView animateWithDuration:0.25 animations:^{
        self.typeView.frame = finalFrame;
    }];
}

- (void)invokeTitleChange {
    if (self.notTheAlert) {  // Prevent multiple alerts from stacking up
        return;
    }
    self.done = YES;
    int randomDelay = arc4random_uniform(16) + 15;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(randomDelay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        self.notTheAlert = YES;
        UIAlertView *alertView = [[UIAlertView alloc] initWithTitle:@"Already have an idea?" message:@"Give your conversation a fitting name." delegate:self cancelButtonTitle:@"Cancel" otherButtonTitles:@"Done", nil];
        //input field
        alertView.alertViewStyle = UIAlertViewStylePlainTextInput;
        [alertView setTag:1];
        [alertView show];
        [self.inputField resignFirstResponder];
    });
}

- (NSInteger)messageIndexForChatTableRow:(NSInteger)row {
    NSInteger currentRow = 0;
    for (NSInteger messageIndex = 0; messageIndex < self.messages.count; messageIndex++) {
        CGMessage *message = self.messages[messageIndex];
        if (currentRow == row) {
            return messageIndex;
        }
        currentRow++;
        if (message.imageAttachment) {
            if (currentRow == row) {
                return messageIndex;
            }
            currentRow++;
        }
    }
    return NSNotFound;
}

- (void)didLongPressChatMessage:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state != UIGestureRecognizerStateBegan) {
        return;
    }
    NSIndexPath *indexPath = [self.chatTableView indexPathForRowAtPoint:[gesture locationInView:self.chatTableView]];
    if (!indexPath) {
        return;
    }
    NSInteger messageIndex = [self messageIndexForChatTableRow:indexPath.row];
    if (messageIndex == NSNotFound || messageIndex >= self.messages.count) {
        return;
    }
    CGMessage *message = self.messages[messageIndex];
    NSString *actionTitle = nil;
    if (message.type == 1) {
        actionTitle = @"Edit & Resend";
    } else if (message.type == 2 && [message.role isEqualToString:@"assistant"]) {
        actionTitle = @"Regenerate";
    } else {
        return;
    }

    self.selectedMessageIndex = messageIndex;
    [self.inputField resignFirstResponder];
    UIAlertView *actionAlert = [[UIAlertView alloc] initWithTitle:@"Message Actions"
                                                          message:nil
                                                         delegate:self
                                                cancelButtonTitle:@"Cancel"
                                                otherButtonTitles:actionTitle, nil];
    actionAlert.tag = 1001;
    [actionAlert show];
}

- (void)editAndResendSelectedMessageWithText:(NSString *)text {
    if (self.selectedMessageIndex < 0 || self.selectedMessageIndex >= self.messages.count) {
        return;
    }
    CGMessage *message = self.messages[self.selectedMessageIndex];
    NSString *trimmedText = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmedText.length == 0 && message.imageHash.length == 0) {
        [CGAPIHelper alert:@"Message Required" withMessage:@"Enter a prompt before resending this message."];
        return;
    }

    message.content = trimmedText;
    message.contentHeight = (int)[self heightForMessage:message inTableView:self.chatTableView];
    NSUInteger firstRemovedIndex = (NSUInteger)self.selectedMessageIndex + 1;
    if (firstRemovedIndex < self.messages.count) {
        [self.messages removeObjectsInRange:NSMakeRange(firstRemovedIndex, self.messages.count - firstRemovedIndex)];
    }
    self.selectedMessageIndex = NSNotFound;
    self.viewingPresentTime = YES;
    [self.chatTableView reloadData];
    [self saveCurrentChat:nil];
    if (message.imageHash.length == 0 && [self promptRequestsImageGeneration:trimmedText]) {
        [CGAPICommunicator createImageGenerationWithContent:trimmedText];
    } else {
        [CGAPICommunicator createChatCompletionwithContent:self.messages];
    }
    [self scrollToBottomAnimated:NO];
}

- (void)regenerateResponseAtSelectedMessage {
    if (self.selectedMessageIndex <= 0 || self.selectedMessageIndex >= self.messages.count) {
        [CGAPIHelper alert:@"Cannot Regenerate" withMessage:@"There is no prompt before this response to regenerate."];
        return;
    }
    CGMessage *response = self.messages[self.selectedMessageIndex];
    CGMessage *prompt = self.messages[self.selectedMessageIndex - 1];
    if (prompt.type != 1 || ![prompt.role isEqualToString:@"user"]) {
        [CGAPIHelper alert:@"Cannot Regenerate" withMessage:@"The prompt for this response could not be found."];
        return;
    }

    NSUInteger firstRemovedIndex = (NSUInteger)self.selectedMessageIndex;
    [self.messages removeObjectsInRange:NSMakeRange(firstRemovedIndex, self.messages.count - firstRemovedIndex)];
    self.selectedMessageIndex = NSNotFound;
    self.viewingPresentTime = YES;
    [self.chatTableView reloadData];
    [self saveCurrentChat:nil];
    if (response.imageAttachment && response.imageHash.length > 0 && prompt.imageHash.length == 0) {
        [CGAPICommunicator createImageGenerationWithContent:prompt.content];
    } else {
        [CGAPICommunicator createChatCompletionwithContent:self.messages];
    }
    [self scrollToBottomAnimated:NO];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (alertView.tag == 1) {
        if (buttonIndex == alertView.firstOtherButtonIndex) {
            NSString *enteredText = [alertView textFieldAtIndex:0].text;
            self.navigationItem.title = enteredText;
            self.notTheAlert = NO;
            [self saveCurrentChat:nil];
            [NSNotificationCenter.defaultCenter postNotificationName:@"RE-CHECK CONVOS" object:nil];
            
        } else if(buttonIndex == alertView.cancelButtonIndex)
            self.notTheAlert = NO;
    } else if (alertView.tag == 1001) {
        if (buttonIndex == alertView.firstOtherButtonIndex &&
            self.selectedMessageIndex >= 0 &&
            self.selectedMessageIndex < self.messages.count) {
            CGMessage *message = self.messages[self.selectedMessageIndex];
            if (message.type == 1) {
                UIAlertView *editAlert = [[UIAlertView alloc] initWithTitle:@"Edit Prompt"
                                                                    message:nil
                                                                   delegate:self
                                                          cancelButtonTitle:@"Cancel"
                                                          otherButtonTitles:@"Resend", nil];
                editAlert.alertViewStyle = UIAlertViewStylePlainTextInput;
                editAlert.tag = 1002;
                [editAlert textFieldAtIndex:0].text = message.content;
                [editAlert show];
            } else {
                [self regenerateResponseAtSelectedMessage];
            }
        } else {
            self.selectedMessageIndex = NSNotFound;
        }
    } else if (alertView.tag == 1002) {
        if (buttonIndex == alertView.firstOtherButtonIndex) {
            [self editAndResendSelectedMessageWithText:[alertView textFieldAtIndex:0].text];
        } else {
            self.selectedMessageIndex = NSNotFound;
        }
    }
}


#pragma mark tableview


- (int)countOfMessages {
    return self.messages.count;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    NSInteger rowCount = 0;
    for (CGMessage *message in self.messages) {
        rowCount++;
        if (message.imageAttachment != nil) {
            rowCount++;
        }
    }
    return rowCount;
}

- (CGFloat)heightForMessage:(CGMessage *)message inTableView:(UITableView *)tableView {
    CGFloat tableWidth = tableView.bounds.size.width;
    if (tableWidth <= 0.0f) {
        tableWidth = self.view.bounds.size.width;
    }
    CGFloat contentWidth = MAX(100.0f, tableWidth - 93.0f);
    NSString *text = message.content ?: @"";
    CGSize textSize = [text sizeWithFont:[UIFont systemFontOfSize:15.0f]
                       constrainedToSize:CGSizeMake(contentWidth, MAXFLOAT)
                           lineBreakMode:NSLineBreakByWordWrapping];
    return MAX(69.0f, ceilf(textSize.height) + 52.0f);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSInteger messageIndex = 0;
    
    for (NSInteger i = 0; i < self.messages.count; i++) {
        CGMessage *message = self.messages[i];
        
        if (indexPath.row == messageIndex) {
            if (message.type == 2) {
                CGChatTableCell* cell = [tableView dequeueReusableCellWithIdentifier:@"Message Cell"];
                CGRect cellFrame = cell.frame;
                cellFrame.size.width = tableView.bounds.size.width;
                cellFrame.size.height = [self heightForMessage:message inTableView:tableView];
                cell.frame = cellFrame;
                [cell layoutIfNeeded];

                [cell.authorLabel setText:message.author];

                if (VERSION_MIN(@"6.0")) {
                    [cell configureWithMessage:message.content];
                    cell.iOS7Separator.hidden = YES;
                } else {
                    [cell.contentTextView setText:message.content];
                }
                
                if(VERSION_MIN(@"7.0")) {
                    [cell.contentView setBackgroundColor:[UIColor colorWithWhite:0.96 alpha:1.0]];
                    [cell.separator setImage:nil];
                    cell.iOS7Separator.hidden = NO;
                    
                }
                
                [cell.contentTextView setHeight:[cell.contentTextView sizeThatFits:CGSizeMake(cell.contentTextView.width, MAXFLOAT)].height];
                
                [cell.avatar setImage:message.avatar];
                cell.avatar.layer.cornerRadius = cell.avatar.frame.size.width / 6.0;
                cell.avatar.layer.masksToBounds = YES;
                
                cell.separator.hidden = (indexPath.row == 0);
                return cell;
            } else if (message.type == 1) {
                CGAuthorTableCell* cell = [tableView dequeueReusableCellWithIdentifier:@"Author Cell"];
                CGRect cellFrame = cell.frame;
                cellFrame.size.width = tableView.bounds.size.width;
                cellFrame.size.height = [self heightForMessage:message inTableView:tableView];
                cell.frame = cellFrame;
                [cell layoutIfNeeded];
                [cell.authorLabel setText:message.author];
                
                [cell.contentTextView setText:message.content];
                
                [cell.contentTextView setHeight:[cell.contentTextView sizeThatFits:CGSizeMake(cell.contentTextView.width, MAXFLOAT)].height];
                if(VERSION_MIN(@"7.0")) {
                    [cell.contentView setBackgroundColor:[UIColor colorWithWhite:0.98 alpha:1.0]];
                    
                    [cell.aOverlay setImage:[UIImage imageNamed:@"iOS7AvatarOverlay"]];
                    [cell.separator setImage:nil];
                    cell.iOS7Separator.hidden = (indexPath.row == 0);
                } else {
                    cell.iOS7Separator.hidden = YES;
                }
                
                [cell.avatar setImage:message.avatar];
                cell.aOverlay.layer.cornerRadius = cell.aOverlay.frame.size.width / 6.0;
                cell.avatar.layer.cornerRadius = cell.avatar.frame.size.width / 6.0;
                cell.avatar.layer.masksToBounds = YES;
                
                cell.separator.hidden = (indexPath.row == 0);
                return cell;
            }
        }
        
        messageIndex++; // Move to the next row
        
        
        //IMAGE THING
        if (message.imageAttachment != nil) {
            if (indexPath.row == messageIndex) {
                if(message.type == 1) {
                    CGImageAttachment *imageCell = [tableView dequeueReusableCellWithIdentifier:@"Image Cell"];
                    imageCell.thumbnail.layer.cornerRadius = 10;
                    imageCell.thumbnail.layer.masksToBounds = YES;
                    imageCell.thumbnail.clipsToBounds = YES;
                    imageCell.thumbnail.contentMode = UIViewContentModeScaleAspectFill;
                    
                    if(VERSION_MIN(@"7.0")) {
                        [imageCell.thumbMask setImage:[UIImage imageNamed:@"iOS7AttachmentCellMask"]];
                    }
                    
                    [imageCell.thumbnail setImage:message.imageAttachment];
                    imageCell.totalThumbView.userInteractionEnabled = YES;
                    [imageCell.contentView setBackgroundColor:[UIColor colorWithWhite:0.98 alpha:1.0]];
                    if (imageCell.totalThumbView.gestureRecognizers.count == 0) {
                        UITapGestureRecognizer *singleTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tappedImage:)];
                        singleTap.numberOfTapsRequired = 1;
                        [imageCell.totalThumbView addGestureRecognizer:singleTap];
                    }
                    return imageCell;
                } else if(message.type == 2) {
                    CGAImageAttachment *imageCell = [tableView dequeueReusableCellWithIdentifier:@"AImage Cell"];
                    
                    
                    if(VERSION_MIN(@"7.0")) {
                        [imageCell.thumbMask setImage:[UIImage imageNamed:@"iOS7AttachmentCellMask"]];
                    }
                    imageCell.thumbnail.layer.cornerRadius = 10;
                    imageCell.thumbnail.layer.masksToBounds = YES;
                    imageCell.thumbnail.clipsToBounds = YES;
                    imageCell.thumbnail.contentMode = UIViewContentModeScaleAspectFill;
                    [imageCell.contentView setBackgroundColor:[UIColor colorWithWhite:0.96 alpha:1.0]];
                    [imageCell.thumbnail setImage:message.imageAttachment];
                    
                    imageCell.totalThumbView.userInteractionEnabled = YES;
                    if (imageCell.totalThumbView.gestureRecognizers.count == 0) {
                        UITapGestureRecognizer *singleTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tappedImage:)];
                        singleTap.numberOfTapsRequired = 1;
                        [imageCell.totalThumbView addGestureRecognizer:singleTap];
                    }
                    return imageCell;
                }
            }
            messageIndex++;
        }
    }
    
    return nil;
}


- (void)scrollViewDidScroll:(UIScrollView *)scrollView{
	self.viewingPresentTime = (scrollView.contentOffset.y >= scrollView.contentSize.height - scrollView.height - 10);
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSInteger messageIndex = 0;
    
    for (CGMessage *message in self.messages) {
        if (indexPath.row == messageIndex) {
            return [self heightForMessage:message inTableView:tableView];
        }
        messageIndex++;
        
        if (message.imageAttachment != nil) {
            if (indexPath.row == messageIndex) {
                return 140; // Fixed height for images
            }
            messageIndex++;
        }
    }
    
    return 44;
}


#pragma mark keyboard
- (void)keyboardWillShow:(NSNotification *)notification {
	if(self.notTheAlert == NO) {
        CGRect keyboardFrame = [[notification.userInfo objectForKey:UIKeyboardFrameEndUserInfoKey] CGRectValue];
        CGFloat keyboardOverlap = 0.0f;
        if (self.view.window) {
            CGRect convertedFrame = [self.view convertRect:keyboardFrame fromView:nil];
            if (CGRectGetMaxY(convertedFrame) >= CGRectGetMaxY(self.view.bounds) - 1.0f) {
                keyboardOverlap = MAX(0.0f, CGRectGetMaxY(self.view.bounds) - CGRectGetMinY(convertedFrame));
            }
        } else {
            keyboardOverlap = keyboardFrame.size.height;
        }
        self.currentKeyboardHeight = keyboardOverlap;

        float keyboardAnimationDuration = [[notification.userInfo objectForKey:UIKeyboardAnimationDurationUserInfoKey] floatValue];
        int keyboardAnimationCurve = [[notification.userInfo objectForKey: UIKeyboardAnimationCurveUserInfoKey] integerValue];
        
        [UIView beginAnimations:nil context:NULL];
        [UIView setAnimationDuration:keyboardAnimationDuration];
        [UIView setAnimationCurve:keyboardAnimationCurve];
        [UIView setAnimationBeginsFromCurrentState:YES];
        [self.chatTableView setHeight:MAX(0.0f, self.view.height - keyboardOverlap - self.toolbar.height)];
        [self.toolbar setY:MAX(0.0f, self.view.height - keyboardOverlap - self.toolbar.height)];
        [UIView commitAnimations];
        
        if(self.viewingPresentTime)
            [self scrollToBottomAnimated:NO];
    }
}


- (void)keyboardWillHide:(NSNotification *)notification {
	self.currentKeyboardHeight = 0.0f;
	float keyboardAnimationDuration = [[notification.userInfo objectForKey:UIKeyboardAnimationDurationUserInfoKey] floatValue];
	int keyboardAnimationCurve = [[notification.userInfo objectForKey: UIKeyboardAnimationCurveUserInfoKey] integerValue];
	
	[UIView beginAnimations:nil context:NULL];
	[UIView setAnimationDuration:keyboardAnimationDuration];
	[UIView setAnimationCurve:keyboardAnimationCurve];
	[UIView setAnimationBeginsFromCurrentState:YES];
	[self.chatTableView setHeight:self.view.height - self.toolbar.height];
	[self.toolbar setY:self.view.height - self.toolbar.height];
	[UIView commitAnimations];
}


//Log
- (BOOL) textViewShouldBeginEditing:(UITextView *)textView {
    self.inputFieldPlaceholder.hidden = self.inputField.text.length != 0;
    return YES;
}

-(void) textViewDidChange:(UITextView *)textView {
    self.inputFieldPlaceholder.hidden = self.inputField.text.length != 0;
}

-(void) textViewDidEndEditing:(UITextView *)textView {
    self.inputFieldPlaceholder.hidden = self.inputField.text.length != 0;
}

//Segues
-(void)prepareForSegue:(UIStoryboardSegue *)segue sender:(id)sender{
	if ([segue.identifier isEqualToString:@"to Viewer"]){
		CGImageViewController *imageViewController = [segue destinationViewController];
		UIImage *selectedImage = self.attachmentImage.image;
        
        if(self.selectedImage != nil) {
            selectedImage = self.selectedImage;
        }
		if ([imageViewController isKindOfClass:CGImageViewController.class]){
            imageViewController.imageToDisplay = selectedImage;
            self.selectedImage = nil;
		}
	}
}


- (void)checkAPICredentials {
    NSString *missingReason = nil;
    if (![CGAPIHelper hasValidConfigurationForCurrentProvider:&missingReason]) {
        [CGAPIHelper alert:@"Warning" withMessage:missingReason];
    } else {
        [CGAPIHelper checkForAPIKeyValidity];
    }
}
@end

