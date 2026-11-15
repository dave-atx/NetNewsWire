//
//  DetailContainerView.swift
//  NetNewsWire
//
//  Created by Brent Simmons on 2/12/19.
//  Copyright © 2019 Ranchero Software. All rights reserved.
//

import AppKit

final class DetailContainerView: NSView, @MainActor NSTextFinderBarContainer {

	@IBOutlet var linkOverlayView: DetailLinkOverlayView!

	var contentViewConstraints: [NSLayoutConstraint]?
	private var contentViewTopToSafeAreaConstraint: NSLayoutConstraint?
	private var contentViewTopToEdgeConstraint: NSLayoutConstraint?
	private var contentViewTopToFindBarConstraint: NSLayoutConstraint?

	/// Under a translucent toolbar, the web view starts at the top and scrolls under it. It insets its content for the toolbar itself,
	/// which takes macOS 26. Earlier, it stays below the toolbar.
	var contentScrollsUnderToolbar: Bool {
		guard #available(macOS 26, *) else {
			return false
		}
		return AppDefaults.toolbarBackground == .translucent
	}

	func updateContentViewTop() {
		// The web view sits below the find bar while it’s visible.
		let topConstraint = if isFindBarVisible {
			contentViewTopToFindBarConstraint
		} else if contentScrollsUnderToolbar {
			contentViewTopToEdgeConstraint
		} else {
			contentViewTopToSafeAreaConstraint
		}
		// Deactivate before activating so they never conflict.
		for constraint in [contentViewTopToSafeAreaConstraint, contentViewTopToEdgeConstraint, contentViewTopToFindBarConstraint] where constraint !== topConstraint {
			constraint?.isActive = false
		}
		topConstraint?.isActive = true
	}

	var contentView: NSView? {
		didSet {
			if contentView == oldValue {
				return
			}

			if let currentConstraints = contentViewConstraints {
				NSLayoutConstraint.deactivate(currentConstraints)
			}
			contentViewConstraints = nil
			contentViewTopToSafeAreaConstraint?.isActive = false
			contentViewTopToEdgeConstraint?.isActive = false
			contentViewTopToFindBarConstraint?.isActive = false
			contentViewTopToSafeAreaConstraint = nil
			contentViewTopToEdgeConstraint = nil
			contentViewTopToFindBarConstraint = nil
			oldValue?.removeFromSuperviewWithoutNeedingDisplay()

			if let contentView = contentView {
				contentView.translatesAutoresizingMaskIntoConstraints = false
				addSubview(contentView, positioned: .below, relativeTo: linkOverlayView)
				// The safe area keeps the article view from extending under the sidebar in column layout on macOS 26,
				// and under the toolbar and status bar when the split view extends under them.
				contentViewTopToSafeAreaConstraint = contentView.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor)
				contentViewTopToEdgeConstraint = contentView.topAnchor.constraint(equalTo: topAnchor)
				contentViewTopToFindBarConstraint = contentView.topAnchor.constraint(equalTo: findBarContainerView.bottomAnchor)
				updateContentViewTop()
				let constraints = [
					contentView.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor),
					contentView.leadingAnchor.constraint(equalTo: safeAreaLayoutGuide.leadingAnchor),
					contentView.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor)
				]
				NSLayoutConstraint.activate(constraints)
				contentViewConstraints = constraints
			}
		}
	}

	override func draw(_ dirtyRect: NSRect) {
		NSColor.controlBackgroundColor.set()
		let r = dirtyRect.intersection(bounds)
		r.fill()
	}

	// MARK: NSTextFinderBarContainer

	@IBOutlet var findBarContainerView: NSView!
	@IBOutlet var findBarHeightConstraint: NSLayoutConstraint!


	public var findBarView: NSView? = nil {
		didSet {
			oldValue?.removeFromSuperview()
		}
	}

	public var isFindBarVisible = false {
		didSet {
			// It seems AppKit assumes the findBarView will be removed from its superview when it's
			// not being shown, so we have to fulfill that expectation in addition to hiding the stack view
			// container we embed it in.
			if
				self.isFindBarVisible,
				let view = findBarView
			{
				view.layoutSubtreeIfNeeded()
				view.frame.origin = NSZeroPoint
				view.frame.size.width = self.findBarContainerView.bounds.width
				findBarContainerView.frame = view.bounds
				findBarHeightConstraint.constant = view.frame.size.height + 1.0
				findBarContainerView.addSubview(view)
			}
			else {
				if let view = findBarView {
					view.removeFromSuperview()
					findBarHeightConstraint.constant = 0
				}
			}

			updateContentViewTop()
		}
	}

	func findBarViewDidChangeHeight() {
		if let height = findBarView?.frame.size.height {
			findBarHeightConstraint.constant = height + 1.0
			findBarContainerView.layoutSubtreeIfNeeded()
			findBarView?.setFrameOrigin(NSPoint.zero)
		}
	}

}
