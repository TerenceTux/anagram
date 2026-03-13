const std = @import("std");
const builtin = @import("builtin");

var debug_allocator: std.heap.DebugAllocator(.{}) = .init;
var alloc: std.mem.Allocator = undefined;

const String_set = struct {
	set: std.ArrayList([]u8),
	
	pub fn init() String_set {
		return .{
			.set = .empty,
		};
	}
	
	pub fn deinit(s: *String_set) void {
		var iter = s.iterator();
		while (iter.next()) |text| {
			alloc.free(text);
		}
		s.set.deinit(alloc);
	}
	
	pub fn add(s: *String_set, text: []const u8) void {
		const contains = for (s.set.items) |string| {
			if (std.mem.eql(u8, text, string)) break true;
		} else false;
		if (!contains) {
			const dup = alloc.dupe(u8, text) catch @panic("No memory");
			s.set.append(alloc, dup) catch @panic("No memory");
		}
	}
	
	pub const Iterator = struct {
		slice: [][]u8,
		i: usize,
		
		pub fn create(slice: [][]u8) Iterator {
			return .{
				.slice = slice,
				.i = 0,
			};
		}
		
		pub fn next(iter: *Iterator) ?[]const u8 {
			if (iter.i >= iter.slice.len) return null;
			
			const val = iter.slice[iter.i];
			iter.i += 1;
			return val;
		}
	};
	
	pub fn iterator(s: String_set) Iterator {
		return .create(s.set.items);
	}
};

const Letter_freq = struct {
	chars: [26]u8,
	
	pub fn create(text: []const u8) Letter_freq {
		var chars = [1]u8 {0} ** 26;
		for (text) |c| {
			chars[c - 'a'] += 1;
		}
		return .{
			.chars = chars,
		};
	}
	
	pub fn empty() Letter_freq {
		return .{
			.chars = [1]u8 {0} ** 26,
		};
	}
	
	pub fn length(freq: *const Letter_freq) usize {
		var total: usize = 0;
		for (freq.chars) |c| {
			total += c;
		}
		return total;
	}
	
	pub fn substract(freq: *const Letter_freq, other: *const Letter_freq) ?Letter_freq {
		var rest = Letter_freq.empty();
		for (freq.chars, other.chars, &rest.chars) |c1, c2, *to| {
			if (c2 > c1) {
				return null;
			}
			to.* = c1 - c2;
		}
		return rest;
	}
};

const Collection = struct {
	map: std.AutoArrayHashMap(Letter_freq, String_set),
	
	pub fn init() Collection {
		return .{
			.map = .init(alloc),
		};
	}
	
	pub fn deinit(collection: *Collection) void {
		var iterator = collection.map.iterator();
		while (iterator.next()) |entry| {
			entry.value_ptr.deinit();
		}
		collection.map.deinit();
	}
	
	pub fn add(collection: *Collection, text: []const u8) void {
		const freq = Letter_freq.create(text);
		if (!collection.map.contains(freq)) {
			collection.map.put(freq, .init()) catch @panic("No memory");
		}
		const set = collection.map.getPtr(freq) orelse unreachable;
		set.add(text);
	}
};

const Database = struct {
	list: std.ArrayList(Collection),
	
	pub fn init() Database {
		return .{
			.list = .empty,
		};
	}
	
	pub fn deinit(db: *Database) void {
		for (db.list.items) |*collectie| {
			collectie.deinit();
		}
		db.list.deinit(alloc);
	}
	
	pub fn must_contain(db: *Database, size: usize) void {
		const count = size + 1;
		if (db.list.items.len < count) {
			const to_add = count - db.list.items.len;
			for (0..to_add) |_| {
				db.extend_size();
			}
		}
		std.debug.assert(db.list.items.len >= count);
	}
	
	pub fn extend_size(db: *Database) void {
		db.list.append(alloc, .init()) catch @panic("No memory");
	}
	
	pub fn add(db: *Database, text: []const u8) void {
		//std.debug.print("Adding {s}\n", .{text});
		db.must_contain(text.len);
		db.list.items[text.len].add(text);
	}
	
	pub fn show_anagrams(db: *Database, word: []const u8) void {
		const freqs = Letter_freq.create(word);
		var prefix = std.ArrayList(u8).empty;
		defer prefix.deinit(alloc);
		db.find_anagrams(freqs, &prefix);
	}
	
	pub fn find_anagrams(db: *Database, freqs: Letter_freq, prefix: *std.ArrayList(u8)) void {
		var length = freqs.length();
		while (length >= 2) {
			defer length -= 1;
			
			if (db.list.items.len <= length) continue;
			const collection = db.list.items[length];
			var iter = collection.map.iterator();
			while (iter.next()) |entry| {
				if (freqs.substract(entry.key_ptr)) |rest| {
					var strings = entry.value_ptr.iterator();
					while (strings.next()) |text| {
						if (rest.length() == 0) {
							std.debug.print("Found: {s} {s}\n", .{prefix.items, text});
						} else {
							prefix.append(alloc, ' ') catch @panic("No memory");
							prefix.appendSlice(alloc, text) catch @panic("No memory");
							db.find_anagrams(rest, prefix);
							prefix.shrinkRetainingCapacity(prefix.items.len - text.len - 1);
						}
					}
				}
			}
		}
		_ = .{db, prefix};
	}
};

fn clean_text(input: []u8) []u8 {
	var to: usize = 0;
	for (input) |c| {
		if (std.ascii.isAlphabetic(c)) {
			input[to] = std.ascii.toLower(c);
			to += 1;
		}
	}
	return input[0..to];
}

pub fn parse_args() []u8 {
	var args = std.process.argsWithAllocator(alloc) catch @panic("Can't get arguments");
	defer args.deinit();
	
	if (!args.skip()) @panic("Arguments error");
	
	const filename = alloc.dupe(u8, args.next() orelse @panic("Give a filename")) catch @panic("No memory");
	return filename;
}

fn read_file(db: *Database, filename: []const u8) void {
	const file = std.fs.cwd().openFile(filename, .{}) catch @panic("Can't open file");
	defer file.close();
	var buffer: [4096]u8 = undefined;
	var reader = file.reader(&buffer);
	while (true) {
		const line = reader.interface.takeDelimiter('\n') catch @panic("Read error") orelse break;
		
		var start: usize = 0;
		for (line, 0..) |c, i| {
			if (!std.ascii.isAlphabetic(c)) {
				if (i != start) {
					const clean = clean_text(line[start..i]);
					db.add(clean);
				}
				start = i + 1;
			}
		}
		if (line.len != start) {
			const clean = clean_text(line[start..line.len]);
			db.add(clean);
		}
	}
}

pub fn main() void {
	alloc = switch (builtin.mode) {
		.Debug, .ReleaseSafe => debug_allocator.allocator(),
		.ReleaseFast, .ReleaseSmall => std.heap.smp_allocator
	};
	
	{
		var db = Database.init();
		defer db.deinit();
		
		const filename = parse_args();
		read_file(&db, filename);
		alloc.free(filename);
		
		
		const stdin = std.fs.File.stdin();
		var buffer: [4096]u8 = undefined;
		var reader = stdin.reader(&buffer);
		while (true) {
			std.debug.print(">>> ", .{});
			const input = reader.interface.takeDelimiter('\n') catch @panic("Read error") orelse break;
			const clean = clean_text(input);
			if (clean.len == 0) continue;
			
			db.show_anagrams(clean);
		}
	}
	std.debug.print("\n", .{});
	
	
	switch (builtin.mode) {
		.Debug, .ReleaseSafe => {
			_ = debug_allocator.deinit();
		},
		else => {},
	}
}

