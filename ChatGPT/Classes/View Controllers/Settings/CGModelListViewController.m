//
//  CGModelListViewController.m
//  ChatGPT
//
//  Created for dynamic model selection (OpenAI & OpenWebUI).
//

#import "CGModelListViewController.h"

static const NSInteger CGManualModelAlertTag = 201;

@interface CGModelListViewController ()

@property (nonatomic, strong) NSArray *allModels;
@property (nonatomic, strong) NSArray *filteredModels;
@property (nonatomic, strong) UISearchBar *searchBar;
@property (nonatomic, strong) UIBarButtonItem *refreshButtonItem;
@property (nonatomic, strong) UIBarButtonItem *loadingButtonItem;
@property (nonatomic, assign) BOOL isLoading;

@end

@implementation CGModelListViewController

- (instancetype)initWithProvider:(CGAPIProviderType)provider {
    self = [super initWithStyle:UITableViewStyleGrouped];
    if (self) {
        _provider = provider;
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
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Models";

    UIColor *accentColor = [UIColor colorWithRed:74/255.0 green:125/255.0 blue:112/255.0 alpha:1.0];

    self.refreshButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh
                                                                           target:self
                                                                           action:@selector(refreshModels:)];
    if (VERSION_MIN(@"7.0")) {
        self.refreshButtonItem.tintColor = accentColor;
    }

    UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    if (!VERSION_MIN(@"7.0")) {
        spinner.activityIndicatorViewStyle = UIActivityIndicatorViewStyleWhite;
    }
    [spinner startAnimating];
    self.loadingButtonItem = [[UIBarButtonItem alloc] initWithCustomView:spinner];
    self.navigationItem.rightBarButtonItem = self.refreshButtonItem;

    self.searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, self.tableView.bounds.size.width, 44.0f)];
    self.searchBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.searchBar.delegate = self;
    self.searchBar.placeholder = @"Filter models...";
    self.searchBar.autocorrectionType = UITextAutocorrectionTypeNo;
    self.searchBar.autocapitalizationType = UITextAutocapitalizationTypeNone;
    if (VERSION_MIN(@"7.0")) {
        self.searchBar.searchBarStyle = UISearchBarStyleMinimal;
    } else {
        self.searchBar.tintColor = accentColor;
    }
    self.tableView.tableHeaderView = self.searchBar;

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleModelsUpdated:)
                                                 name:CGModelsDidUpdateNotification
                                               object:nil];

    [self reloadCachedModels];

    if (self.allModels.count == 0 && [CGAPIHelper hasValidConfigurationForProvider:self.provider missingReason:nil]) {
        [self refreshModels:nil];
    }
}

- (void)handleModelsUpdated:(NSNotification *)notification {
    [self reloadCachedModels];
}

- (void)reloadCachedModels {
    self.allModels = [CGAPIHelper cachedModelsForProvider:self.provider];
    [self applySearchFilter:self.searchBar.text];
    [self.tableView reloadData];
}

- (void)applySearchFilter:(NSString *)query {
    NSString *trimmed = [query stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0) {
        self.filteredModels = self.allModels;
        return;
    }

    NSMutableArray *matches = [NSMutableArray array];
    for (NSDictionary *model in self.allModels) {
        NSString *name = model[@"name"] ?: @"";
        NSString *modelId = model[@"id"] ?: @"";
        if ([name rangeOfString:trimmed options:NSCaseInsensitiveSearch].location != NSNotFound ||
            [modelId rangeOfString:trimmed options:NSCaseInsensitiveSearch].location != NSNotFound) {
            [matches addObject:model];
        }
    }
    self.filteredModels = matches;
}

- (void)setLoadingState:(BOOL)loading {
    self.isLoading = loading;
    self.navigationItem.rightBarButtonItem = loading ? self.loadingButtonItem : self.refreshButtonItem;
    [self.tableView reloadData];
}

- (void)refreshModels:(id)sender {
    if (self.isLoading) {
        return;
    }

    [self.searchBar resignFirstResponder];
    [self setLoadingState:YES];

    __weak typeof(self) weakSelf = self;
    [CGAPIHelper fetchModelsForProvider:self.provider completion:^(NSArray *models, NSError *error, NSString *errorMessage) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) {
            return;
        }
        [strongSelf setLoadingState:NO];

        if (models) {
            [strongSelf reloadCachedModels];
        } else if (errorMessage.length > 0) {
            [CGAPIHelper alert:@"Could Not Fetch Models" withMessage:errorMessage];
        }
    }];
}

#pragma mark - UISearchBarDelegate

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {
    [self applySearchFilter:searchText];
    [self.tableView reloadData];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
}

#pragma mark - UITableViewDataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 2;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) {
        NSString *providerName = [CGAPIHelper providerDisplayName:self.provider];
        if (self.allModels.count > 0) {
            return [NSString stringWithFormat:@"%@ Models (%lu)", providerName, (unsigned long)self.allModels.count];
        }
        return [NSString stringWithFormat:@"%@ Models", providerName];
    }
    return @"Options";
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) {
        return (self.filteredModels.count > 0) ? (NSInteger)self.filteredModels.count : 1;
    }
    return 2;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        if (self.filteredModels.count == 0) {
            static NSString *emptyId = @"EmptyModelCell";
            UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:emptyId];
            if (!cell) {
                cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:emptyId];
            }
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            cell.accessoryType = UITableViewCellAccessoryNone;
            cell.textLabel.textColor = [UIColor grayColor];
            cell.textLabel.font = [UIFont systemFontOfSize:14.0f];
            if (self.isLoading) {
                cell.textLabel.text = @"Fetching models from server...";
            } else if (self.searchBar.text.length > 0 && self.allModels.count > 0) {
                cell.textLabel.text = @"No matching models.";
            } else {
                cell.textLabel.text = @"No models loaded. Tap Refresh to fetch.";
            }
            return cell;
        }

        static NSString *modelCellId = @"ModelCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:modelCellId];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:modelCellId];
        }

        NSDictionary *model = self.filteredModels[indexPath.row];
        NSString *modelId = model[@"id"] ?: @"";
        NSString *displayName = model[@"name"] ?: modelId;
        NSString *ownedBy = model[@"owned_by"] ?: @"";
        NSString *selectedModel = [CGAPIHelper selectedModelForProvider:self.provider];

        cell.selectionStyle = UITableViewCellSelectionStyleBlue;
        cell.textLabel.text = displayName;
        cell.textLabel.textColor = [UIColor darkTextColor];
        cell.textLabel.font = [UIFont boldSystemFontOfSize:15.0f];

        if (![displayName isEqualToString:modelId]) {
            cell.detailTextLabel.text = modelId;
        } else if (ownedBy.length > 0) {
            cell.detailTextLabel.text = ownedBy;
        } else {
            cell.detailTextLabel.text = nil;
        }
        cell.detailTextLabel.textColor = [UIColor grayColor];

        cell.accessoryType = [modelId isEqualToString:selectedModel]
            ? UITableViewCellAccessoryCheckmark
            : UITableViewCellAccessoryNone;
        return cell;
    }

    static NSString *actionCellId = @"ActionCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:actionCellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:actionCellId];
    }
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.textLabel.textColor = [UIColor colorWithRed:74/255.0 green:125/255.0 blue:112/255.0 alpha:1.0];
    cell.textLabel.font = [UIFont boldSystemFontOfSize:15.0f];
    if (indexPath.row == 0) {
        cell.textLabel.text = self.isLoading ? @"Refreshing..." : @"Refresh Model List";
    } else {
        cell.textLabel.text = @"Enter Model ID Manually...";
    }
    return cell;
}

#pragma mark - UITableViewDelegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    [self.searchBar resignFirstResponder];

    if (indexPath.section == 0) {
        if (self.filteredModels.count == 0) {
            return;
        }
        NSDictionary *model = self.filteredModels[indexPath.row];
        NSString *modelId = model[@"id"];
        if (modelId.length > 0) {
            [CGAPIHelper setSelectedModel:modelId forProvider:self.provider];
            [self.tableView reloadData];
        }
        return;
    }

    if (indexPath.row == 0) {
        [self refreshModels:nil];
    } else if (indexPath.row == 1) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Custom Model ID"
                                                        message:@"Enter the exact model identifier to use for chat completions."
                                                       delegate:self
                                              cancelButtonTitle:@"Cancel"
                                              otherButtonTitles:@"Save", nil];
        alert.alertViewStyle = UIAlertViewStylePlainTextInput;
        alert.tag = CGManualModelAlertTag;
        [alert textFieldAtIndex:0].text = [CGAPIHelper selectedModelForProvider:self.provider];
        [alert textFieldAtIndex:0].autocorrectionType = UITextAutocorrectionTypeNo;
        [alert textFieldAtIndex:0].autocapitalizationType = UITextAutocapitalizationTypeNone;
        [alert show];
    }
}

#pragma mark - UIAlertViewDelegate

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (alertView.tag == CGManualModelAlertTag && buttonIndex == alertView.firstOtherButtonIndex) {
        NSString *entered = [[alertView textFieldAtIndex:0].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (entered.length > 0) {
            [CGAPIHelper setSelectedModel:entered forProvider:self.provider];
            [self.tableView reloadData];
        }
    }
}

@end
