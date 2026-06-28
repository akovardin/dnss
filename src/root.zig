//! By convention, root.zig is the root source file when making a package.
const std = @import("std");
const Io = std.Io;

pub const DnsHeader = extern struct {
    id: u16, // Transaction ID
    flags: u16, // Query flags
    qdcount: u16, // Number of questions
    ancount: u16, // Number of answers
    nscount: u16, // Number of authority records
    arcount: u16, // Number of additional records
};

pub fn buildHeader(buf: []u8) void {
    const h = std.mem.bytesAsValue(DnsHeader, buf[0..@sizeOf(DnsHeader)]);
    h.id = std.mem.nativeToBig(u16, 0xAAAA); // arbitrary transaction ID
    h.flags = std.mem.nativeToBig(u16, 0x0100); // standard query, recursion desired
    h.qdcount = std.mem.nativeToBig(u16, 1); // one question
    h.ancount = 0;
    h.nscount = 0;
    h.arcount = 0;
}

pub fn encodeDomain(buf: []u8, offset: usize, domain: []const u8) usize {
    var pos = offset;
    var label_len_pos = pos;
    var label_len: u8 = 0;
    pos += 1; // reserve space for first label length

    for (domain) |ch| {
        if (ch == '.') {
            buf[label_len_pos] = label_len;
            label_len = 0;
            label_len_pos = pos;
            pos += 1; // reserve space for next label length
        } else {
            buf[pos] = ch;
            pos += 1;
            label_len += 1;
        }
    }

    buf[label_len_pos] = label_len; // fill in final label length
    buf[pos] = 0x00; // null terminator
    pos += 1;

    // QTYPE: A record (0x0001)
    std.mem.writeInt(u16, buf[pos..][0..2], 1, .big);
    pos += 2;

    // QCLASS: IN (0x0001)
    std.mem.writeInt(u16, buf[pos..][0..2], 1, .big);
    pos += 2;

    return pos;
}

pub fn parseResponse(response: []const u8) void {
    if (response.len < @sizeOf(DnsHeader)) return;

    const h = std.mem.bytesAsValue(DnsHeader, response[0..@sizeOf(DnsHeader)]);
    const rcode: u8 = @intCast(std.mem.bigToNative(u16, h.flags) & 0x000F);

    if (rcode == 3) {
        std.debug.print("NXDOMAIN - domain does not exist.\n", .{});
        return;
    }

    if (rcode != 0) {
        std.debug.print("DNS ERROR - RCODE {d}\n", .{rcode});
        return;
    }

    const answers = std.mem.bigToNative(u16, h.ancount);

    // Skip question section — walk past the name and QTYPE/QCLASS
    var offset: usize = @sizeOf(DnsHeader);
    while (offset < response.len and response[offset] != 0x00) {
        offset += @as(usize, response[offset]) + 1;
    }

    if (offset >= response.len) {
        return;
    }

    offset += 1; // skip null terminator
    offset += 4; // skip QTYPE + QCLASS

    for (0..answers) |_| {
        if (offset >= response.len) {
            return;
        }

        // Skip name — handles 2-byte compression pointer (top bits 0b11)
        if (response[offset] & 0xC0 == 0xC0) {
            offset += 2;
        } else {
            while (offset < response.len and response[offset] != 0x00) {
                offset += @as(usize, response[offset]) + 1;
            }
            if (offset >= response.len) return;
            offset += 1;
        }

        if (offset + 10 > response.len) return;

        const rtype = std.mem.readInt(u16, response[offset..][0..2], .big);
        offset += 2;
        const rclass = std.mem.readInt(u16, response[offset..][0..2], .big);
        _ = rclass;
        offset += 2;
        const ttl = std.mem.readInt(u32, response[offset..][0..4], .big);
        offset += 4;
        const rdlength = std.mem.readInt(u16, response[offset..][0..2], .big);
        offset += 2;

        if (rtype == 1 and rdlength == 4) {
            if (offset + 4 > response.len) {
                return;
            }
            const ip = response[offset..][0..4];
            std.debug.print("Resolved IP: {d}.{d}.{d}.{d}\n", .{ ip[0], ip[1], ip[2], ip[3] });
            std.debug.print("TTL        : {d} seconds\n", .{ttl});
        }

        offset += rdlength;
    }
}
