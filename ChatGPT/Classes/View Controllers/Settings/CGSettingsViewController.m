//
//  CGSettingsViewController.m
//  ChatGPT
//
//  Created for provider & model configuration (OpenAI / OpenWebUI).
//

#import "CGSettingsViewController.h"
#import "CGModelListViewController.h"

static const NSInteger CGImageModelAlertTag = 301;

@interface CGSettingsViewController ()

@property (nonatomic, strong) UITextField *baseURLField;
@property (nonatomic, strong) UITextField *apiKeyField;
@property (nonatomic, assign) CGAPIProviderType selectedProvider;

@end

@implementation CGSettingsViewController

- (instancetype)init {
    self = [super initWithStyle:UITableViewStyleGrouped];
    if (self) {
        _launchedFromOnboarding = NO;
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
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

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Settings";
    self.selectedProvider = [CGAPIHelper currentProvider];

    [self setupTextFields];
    [self populateFieldsForSelectedProvider];

    if (self.launchedFromOnboarding) {
        UIBarButtonItem *doneItem = [[UIBarButtonItem alloc] initWithTitle:@"Done"
                                                                     style:UIBarButtonItemStyleDone
                                                                    target:self
                                                                    action:@selector(finishOnboarding:)];
        if (VERSION_MIN(@"7.0")) {
            doneItem.tintColor = [UIColor colorWithRed:74/255.0 green:125/255.0 blue:112/255.0 alpha:1.0];
        }
        self.navigationItem.rightBarButtonItem = doneItem;
    }

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleModelsUpdated:)
                                                 name:CGModelsDidUpdateNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleModelsUpdated:)
                                                 name:CGWebSearchDidChangeNotification
                                               object:nil];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if (!VERSION_MIN(@"7.0")) {
        NSDictionary *titleTextAttributes = @{
            UITextAttributeTextColor: [UIColor colorWithRed:74/255.0 green:125/255.0 blue:112/255.0 alpha:1.0],
            UITextAttributeTextShadowOffset: [NSValue valueWithUIOffset:UIOffsetMake(0, 1)],
            UITextAttributeTextShadowColor: [UIColor whiteColor]
        };
        [self.navigationController.navigationBar setTitleTextAttributes:titleTextAttributes];
    }
    [self.tableView reloadData];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self commitCurrentInputs];
}

- (void)setupTextFields {
    self.baseURLField = [self createStandardTextFieldWithSecure:NO returnKey:UIReturnKeyNext];
    self.baseURLField.keyboardType = UIKeyboardTypeURL;

    self.apiKeyField = [self createStandardTextFieldWithSecure:YES returnKey:UIReturnKeyDone];
    self.apiKeyField.keyboardType = UIKeyboardTypeASCIICapable;
}

- (UITextField *)createStandardTextFieldWithSecure:(BOOL)secure returnKey:(UIReturnKeyType)returnKey {
    UITextField *field = [[UITextField alloc] initWithFrame:CGRectZero];
    field.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    field.borderStyle = UITextBorderStyleRoundedRect;
    field.font = [UIFont systemFontOfSize:15.0f];
    field.textColor = [UIColor darkTextColor];
    field.autocorrectionType = UITextAutocorrectionTypeNo;
    field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    field.clearButtonMode = UITextFieldViewModeWhileEditing;
    field.contentVerticalAlignment = UIControlContentVerticalAlignmentCenter;
    field.secureTextEntry = secure;
    field.returnKeyType = returnKey;
    field.delegate = self;
    return field;
}

- (void)populateFieldsForSelectedProvider {
    self.baseURLField.text = [CGAPIHelper baseURLForProvider:self.selectedProvider];
    self.apiKeyField.text = [CGAPIHelper apiKeyForProvider:self.selectedProvider];

    if (self.selectedProvider == CGAPIProviderOpenWebUI) {
        self.baseURLField.placeholder = @"https://your-openwebui-host";
        self.apiKeyField.placeholder = @"Enter OpenWebUI API key";
    } else {
        self.baseURLField.placeholder = CGDefaultOpenAIBaseURL;
        self.apiKeyField.placeholder = @"sk-...";
    }
}

- (void)commitCurrentInputs {
    [CGAPIHelper setBaseURL:self.baseURLField.text forProvider:self.selectedProvider];
    [CGAPIHelper setAPIKey:self.apiKeyField.text forProvider:self.selectedProvider];
}

- (void)handleModelsUpdated:(NSNotification *)notification {
    [self.tableView reloadData];
}

- (void)finishOnboarding:(id)sender {
    [self.view endEditing:YES];
    [self commitCurrentInputs];

    NSString *missingReason = nil;
    if (![CGAPIHelper hasValidConfigurationForProvider:self.selectedProvider missingReason:&missingReason]) {
        [CGAPIHelper alert:@"Configuration Incomplete" withMessage:missingReason];
        return;
    }

    [[NSUserDefaults standardUserDefaults] setBool:YES forKey:@"firstLaunch"];
    [[NSUserDefaults standardUserDefaults] synchronize];

    if ([CGAPIHelper cachedModelsForProvider:self.selectedProvider].count == 0) {
        [CGAPIHelper fetchModelsForProvider:self.selectedProvider completion:nil];
    }

    [self.navigationController dismissViewControllerAnimated:YES completion:nil];
}

- (void)saveAndFetchModels {
    [self.view endEditing:YES];
    [self commitCurrentInputs];

    NSString *missingReason = nil;
    if (![CGAPIHelper hasValidConfigurationForProvider:self.selectedProvider missingReason:&missingReason]) {
        [CGAPIHelper alert:@"Missing Information" withMessage:missingReason];
        return;
    }

    [SVProgressHUD showWithStatus:@"Fetching models..." maskType:SVProgressHUDMaskTypeGradient];

    CGAPIProviderType targetProvider = self.selectedProvider;
    __weak typeof(self) weakSelf = self;
    [CGAPIHelper fetchModelsForProvider:targetProvider completion:^(NSArray *models, NSError *error, NSString *errorMessage) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        [SVProgressHUD dismiss];

        if (models) {
            if (strongSelf.launchedFromOnboarding) {
                [[NSUserDefaults standardUserDefaults] setBool:YES forKey:@"firstLaunch"];
                [[NSUserDefaults standardUserDefaults] synchronize];
            }
            NSString *status = [NSString stringWithFormat:@"Loaded %lu model%@", (unsigned long)models.count, (models.count == 1 ? @"" : @"s")];
            [SVProgressHUD showSuccessWithStatus:status];
            [strongSelf.tableView reloadData];
        } else {
            [CGAPIHelper alert:@"Connection Error" withMessage:(errorMessage ?: @"Could not fetch models from server.")];
        }
    }];
}

#pragma mark - UITextFieldDelegate

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    if (textField == self.baseURLField) {
        [self.apiKeyField becomeFirstResponder];
    } else {
        [textField resignFirstResponder];
        [self commitCurrentInputs];
    }
    return YES;
}

- (void)textFieldDidEndEditing:(UITextField *)textField {
    [self commitCurrentInputs];
}

#pragma mark - UITableViewDataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 3;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) {
        return @"API Provider";
    } else if (section == 1) {
        return (self.selectedProvider == CGAPIProviderOpenWebUI) ? @"OpenWebUI Server" : @"OpenAI Server";
    } else {
        return (self.selectedProvider == CGAPIProviderOpenWebUI) ? @"Models & Features" : @"Models";
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 0) {
        return @"Select OpenAI (with a custom or default Base URL) or your OpenWebUI server.";
    } else if (section == 1) {
        if (self.selectedProvider == CGAPIProviderOpenWebUI) {
            return @"Enter your OpenWebUI Base URL (e.g. https://chat.example.com) and your OpenWebUI API key.";
        }
        return @"Leave Base URL as https://api.openai.com or enter any OpenAI-compatible Base URL.";
    }
    if (self.selectedProvider == CGAPIProviderOpenWebUI) {
        return @"Tap Completion Model to browse or refresh models. Enable Web Search for OpenWebUI models that support web search.";
    }
    return @"Tap Completion Model to browse or refresh dynamically fetched models.";
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) {
        return 2;
    } else if (section == 1) {
        return 3;
    }
    return (self.selectedProvider == CGAPIProviderOpenWebUI) ? 3 : 2;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        static NSString *providerCellId = @"ProviderCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:providerCellId];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:providerCellId];
        }

        CGAPIProviderType rowProvider = (indexPath.row == 0) ? CGAPIProviderOpenAI : CGAPIProviderOpenWebUI;
        cell.textLabel.text = [CGAPIHelper providerDisplayName:rowProvider];
        cell.detailTextLabel.text = (rowProvider == CGAPIProviderOpenAI)
            ? @"OpenAI or compatible endpoint"
            : @"Self-hosted OpenWebUI instance";
        cell.detailTextLabel.textColor = [UIColor grayColor];
        cell.accessoryType = (self.selectedProvider == rowProvider)
            ? UITableViewCellAccessoryCheckmark
            : UITableViewCellAccessoryNone;
        return cell;
    }

    if (indexPath.section == 1) {
        if (indexPath.row == 0 || indexPath.row == 1) {
            NSString *cellId = (indexPath.row == 0) ? @"BaseURLCell" : @"APIKeyCell";
            UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellId];
            if (!cell) {
                cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:cellId];
                cell.selectionStyle = UITableViewCellSelectionStyleNone;

                UILabel *titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
                titleLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
                titleLabel.font = [UIFont systemFontOfSize:12.0f];
                titleLabel.textColor = [UIColor grayColor];
                titleLabel.backgroundColor = [UIColor clearColor];
                titleLabel.tag = 100;
                [cell.contentView addSubview:titleLabel];

                UITextField *field = (indexPath.row == 0) ? self.baseURLField : self.apiKeyField;
                CGFloat contentWidth = cell.contentView.bounds.size.width;
                if (contentWidth <= 0.0f) {
                    contentWidth = MAX(120.0f, self.tableView.bounds.size.width - 30.0f);
                }
                titleLabel.frame = CGRectMake(15.0f, 7.0f, MAX(90.0f, contentWidth - 30.0f), 18.0f);
                field.frame = CGRectMake(15.0f, 29.0f, MAX(120.0f, contentWidth - 30.0f), 36.0f);
                [cell.contentView addSubview:field];
            }

            UILabel *titleLabel = (UILabel *)[cell.contentView viewWithTag:100];
            titleLabel.text = (indexPath.row == 0) ? @"Base URL" : @"API Key";
            return cell;
        }

        static NSString *fetchCellId = @"FetchModelsButtonCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:fetchCellId];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:fetchCellId];
        }
        cell.textLabel.text = @"Save & Fetch Models";
        cell.textLabel.textAlignment = NSTextAlignmentCenter;
        cell.textLabel.font = [UIFont boldSystemFontOfSize:15.0f];
        cell.textLabel.textColor = [UIColor colorWithRed:74/255.0 green:125/255.0 blue:112/255.0 alpha:1.0];
        return cell;
    }

    if (self.selectedProvider == CGAPIProviderOpenWebUI && indexPath.row == 1) {
        static NSString *webSearchCellId = @"WebSearchToggleCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:webSearchCellId];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:webSearchCellId];
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            UISwitch *toggle = [[UISwitch alloc] initWithFrame:CGRectZero];
            if ([toggle respondsToSelector:@selector(setOnTintColor:)]) {
                toggle.onTintColor = [UIColor colorWithRed:74/255.0 green:125/255.0 blue:112/255.0 alpha:1.0];
            }
            [toggle addTarget:self action:@selector(webSearchSwitchChanged:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = toggle;
        }
        cell.textLabel.text = @"Web Search";
        UISwitch *toggle = (UISwitch *)cell.accessoryView;
        toggle.on = [CGAPIHelper isOpenWebUIWebSearchEnabled];
        return cell;
    }

    static NSString *modelRowId = @"ModelSettingCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:modelRowId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:modelRowId];
    }

    if (indexPath.row == 0) {
        cell.textLabel.text = @"Completion Model";
        NSString *selected = [CGAPIHelper selectedModelForProvider:self.selectedProvider];
        cell.detailTextLabel.text = (selected.length > 0) ? selected : @"Select model";
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    } else {
        cell.textLabel.text = @"Image Model";
        NSString *imageModel = [[NSUserDefaults standardUserDefaults] stringForKey:@"i-aiModel"];
        cell.detailTextLabel.text = (imageModel.length > 0) ? imageModel : @"dall-e-3";
        cell.accessoryType = UITableViewCellAccessoryNone;
    }
    return cell;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 1 && (indexPath.row == 0 || indexPath.row == 1)) {
        return 74.0f;
    }
    return 44.0f;
}

- (void)webSearchSwitchChanged:(UISwitch *)sender {
    [CGAPIHelper setOpenWebUIWebSearchEnabled:sender.isOn];
}

#pragma mark - UITableViewDelegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];

    if (indexPath.section == 0) {
        CGAPIProviderType newProvider = (indexPath.row == 0) ? CGAPIProviderOpenAI : CGAPIProviderOpenWebUI;
        if (newProvider != self.selectedProvider) {
            [self.view endEditing:YES];
            [self commitCurrentInputs];
            self.selectedProvider = newProvider;
            [CGAPIHelper setCurrentProvider:newProvider];
            [self populateFieldsForSelectedProvider];
            [self.tableView reloadData];

            if ([CGAPIHelper hasValidConfigurationForProvider:newProvider missingReason:nil]) {
                [CGAPIHelper fetchModelsForProvider:newProvider completion:nil];
            }
        }
        return;
    }

    if (indexPath.section == 1 && indexPath.row == 2) {
        [self saveAndFetchModels];
        return;
    }

    if (indexPath.section == 2) {
        [self.view endEditing:YES];
        [self commitCurrentInputs];

        NSInteger imageModelRow = (self.selectedProvider == CGAPIProviderOpenWebUI) ? 2 : 1;
        if (indexPath.row == 0) {
            CGModelListViewController *modelVC = [[CGModelListViewController alloc] initWithProvider:self.selectedProvider];
            [self.navigationController pushViewController:modelVC animated:YES];
        } else if (indexPath.row == imageModelRow) {
            UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Image Model"
                                                            message:@"Enter the model identifier to use for image generation."
                                                           delegate:self
                                                  cancelButtonTitle:@"Cancel"
                                                  otherButtonTitles:@"Save", nil];
            alert.alertViewStyle = UIAlertViewStylePlainTextInput;
            alert.tag = CGImageModelAlertTag;
            NSString *current = [[NSUserDefaults standardUserDefaults] stringForKey:@"i-aiModel"];
            [alert textFieldAtIndex:0].text = (current.length > 0) ? current : @"dall-e-3";
            [alert textFieldAtIndex:0].autocorrectionType = UITextAutocorrectionTypeNo;
            [alert textFieldAtIndex:0].autocapitalizationType = UITextAutocapitalizationTypeNone;
            [alert show];
        }
    }
}

#pragma mark - UIAlertViewDelegate

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (alertView.tag == CGImageModelAlertTag && buttonIndex == alertView.firstOtherButtonIndex) {
        NSString *entered = [[alertView textFieldAtIndex:0].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (entered.length > 0) {
            [[NSUserDefaults standardUserDefaults] setObject:entered forKey:@"i-aiModel"];
            [[NSUserDefaults standardUserDefaults] synchronize];
            [self.tableView reloadData];
        }
    }
}

@end
