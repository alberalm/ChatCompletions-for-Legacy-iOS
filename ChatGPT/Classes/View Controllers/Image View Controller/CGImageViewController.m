//
//  CGImageViewController.m
//  ChatGPT
//
//  Created by XML on 22/02/25.
//  Copyright (c) 2025 XML. All rights reserved.
//

#import "CGImageViewController.h"
#import "CGAPIHelper.h"

@interface CGImageViewController ()

@end

@implementation CGImageViewController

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

- (void)viewDidLoad{
	[super viewDidLoad];

    self.scrollView.delegate = self;
    self.scrollView.minimumZoomScale = 1.0;
    self.scrollView.maximumZoomScale = 4.0;
    self.scrollView.zoomScale = 1.0;

    if (self.imageToDisplay) {
        self.imageView.image = self.imageToDisplay;
    }
    self.view.backgroundColor = [UIColor blackColor];
    
    UIImage *clearImage = [UIImage new]; // Blank image
    [self.navigationController.navigationBar setBackgroundImage:clearImage forBarMetrics:UIBarMetricsDefault];

    
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat topInset = VERSION_MIN(@"7.0") ? 20.0f : 0.0f;
    CGRect navFrame = self.navigationBar.frame;
    navFrame.origin.x = 0.0f;
    navFrame.origin.y = topInset;
    navFrame.size.width = self.view.bounds.size.width;
    navFrame.size.height = 44.0f;
    self.navigationBar.frame = navFrame;

    self.scrollView.frame = self.view.bounds;
    if (fabs(self.scrollView.zoomScale - 1.0f) < 0.01f) {
        CGFloat navBottom = CGRectGetMaxY(navFrame);
        self.imageView.frame = CGRectMake(0.0f,
                                          navBottom,
                                          self.scrollView.bounds.size.width,
                                          MAX(0.0f, self.scrollView.bounds.size.height - navBottom));
        self.scrollView.contentSize = self.scrollView.bounds.size;
    }
}
-(UIView *)viewForZoomingInScrollView:(UIScrollView *)scrollView {
    return self.imageView;
}

- (void)viewDidUnload {
	[self setImageView:nil];
    [self setScrollView:nil];
	[super viewDidUnload];
}

- (IBAction)done:(id)sender {
    [self dismissViewControllerAnimated:YES completion:nil];
}

@end
