//
//  MinifluxModelDecodingTests.swift
//  AccountTests
//
//  Created by Dave Marquard on 7/7/26.
//  Copyright © 2026 Ranchero Software, LLC. All rights reserved.
//

import Foundation
import Testing
@testable import Account

struct MinifluxModelDecodingTests {

	@Test func entriesResponse() throws {
		let resourceURL = try #require(Bundle.module.resourceURL)
		let data = try Data(contentsOf: resourceURL.appendingPathComponent("JSON/miniflux_entries_page1.json"))
		let entries = try JSONDecoder().decode(MinifluxEntriesResponse.self, from: data).entries

		let unreadStarred = try #require(entries.first { $0.entryID == 5001 })
		#expect(unreadStarred.status == .unread)
		#expect(unreadStarred.starred == true)
		// published_at has fractional seconds, which JSONDecoder’s .iso8601 strategy can’t parse.
		#expect(unreadStarred.parsedDatePublished != nil)

		let read = try #require(entries.first { $0.entryID == 5002 })
		#expect(read.status == .read)

		let missingAuthor = try #require(entries.first { $0.entryID == 5003 })
		#expect(missingAuthor.author == nil)

		let emptyEnclosures = try #require(entries.first { $0.entryID == 5004 })
		#expect(emptyEnclosures.enclosures?.isEmpty == true)
		#expect(emptyEnclosures.attachments == nil)

		let withEnclosures = try #require(entries.first { $0.entryID == 5005 })
		let attachments = try #require(withEnclosures.attachments)
		#expect(attachments.map(\.url) == ["https://media.example/ep1.mp3", "https://media.example/ep1.jpg"])
		#expect(attachments.first?.sizeInBytes == 1234567)
		#expect(attachments.last?.sizeInBytes == nil)
		#expect(withEnclosures.imageURL == "https://media.example/ep1.jpg")
	}

	// MARK: - fields= responses

	@Test func feedsResponseWithLimitedFields() throws {
		let feeds = try decode([MinifluxFeed].self, from: "miniflux_feeds_fields.json")
		#expect(feeds.count == 4)

		let feed = try #require(feeds.first { $0.feedID == 201 })
		#expect(feed.feedURL == "https://miniflux.test/feeds/fields-a.xml")
		#expect(feed.siteURL == "https://fields-a.example")
		#expect(feed.title == "Fields Feed A")
		#expect(feed.category?.categoryID == 10)
		#expect(feed.category?.title == "All")

		// A fields-limited response omits "category" for an uncategorized feed.
		let feedWithoutCategory = try #require(feeds.first { $0.feedID == 204 })
		#expect(feedWithoutCategory.category == nil)
		#expect(feedWithoutCategory.title == "Fields Feed D")
	}

	@Test func entriesResponseWithLimitedFields() throws {
		let response = try decode(MinifluxEntriesResponse.self, from: "miniflux_entries_fields.json")
		#expect(response.total == 4)
		#expect(response.entries.count == 4)

		let withEnclosure = try #require(response.entries.first { $0.entryID == 6001 })
		#expect(withEnclosure.feedID == 201)
		#expect(withEnclosure.status == .unread)
		#expect(withEnclosure.starred == true)
		let enclosure = try #require(withEnclosure.enclosures?.first)
		#expect(enclosure.url == "https://media.example/fields-ep1.mp3")
		#expect(enclosure.mimeType == "audio/mpeg")

		let nullAuthor = try #require(response.entries.first { $0.entryID == 6002 })
		#expect(nullAuthor.author == nil)
		#expect(nullAuthor.enclosures?.isEmpty == true)

		// Explicit JSON nulls for the optional fields, not just absent keys.
		let allNulls = try #require(response.entries.first { $0.entryID == 6003 })
		#expect(allNulls.title == nil)
		#expect(allNulls.url == nil)
		#expect(allNulls.contentHTML == nil)
		#expect(allNulls.parsedDatePublished == nil)
		#expect(allNulls.status == .unread)
		#expect(allNulls.starred == false)

		// Only the required keys.
		let minimal = try #require(response.entries.first { $0.entryID == 6004 })
		#expect(minimal.feedID == 204)
		#expect(minimal.title == nil)
		#expect(minimal.author == nil)
		#expect(minimal.enclosures == nil)
	}
}

private extension MinifluxModelDecodingTests {

	func decode<T: Decodable>(_ type: T.Type, from fileName: String) throws -> T {
		let resourceURL = try #require(Bundle.module.resourceURL)
		let data = try Data(contentsOf: resourceURL.appendingPathComponent("JSON/\(fileName)"))
		return try JSONDecoder().decode(type, from: data)
	}
}
