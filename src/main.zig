const std = @import("std");
const dnss = @import("dnss");
const net = std.Io.net;

pub fn main(init: std.process.Init) !void {
    const args = init.minimal.args.vector;
    const domain: []const u8 = if (args.len > 1) std.mem.span(args[1]) else "google.com";

    var buf: [512]u8 = undefined;

    // Build DNS query
    dnss.buildHeader(buf[0..]);
    const header_len = @sizeOf(dnss.DnsHeader);
    const question_len = dnss.encodeDomain(buf[header_len..], 0, domain);
    const total_len = header_len + question_len;

    // Bind UDP socket (ephemeral port on all interfaces)
    const local = try net.IpAddress.parseIp4("0.0.0.0", 0);
    const socket = try net.IpAddress.bind(&local, init.io, .{ .mode = .dgram });
    defer socket.close(init.io);

    // Google DNS server
    const server = try net.IpAddress.parseIp4("8.8.8.8", 53);

    // Print the raw DNS query bytes
    std.debug.print("DNS query ({d} bytes):\n", .{total_len});
    for (buf[0..total_len], 0..) |byte, i| {
        if (i % 16 == 0) std.debug.print("  ", .{});
        std.debug.print("{X:0>2} ", .{byte});
        if (i % 16 == 15) std.debug.print("\n", .{});
    }
    std.debug.print("\n", .{});

    // Send query
    try socket.send(init.io, &server, buf[0..total_len]);
    std.debug.print("Query: {s} ({d} bytes) -> 8.8.8.8:53\n\n", .{ domain, total_len });

    // Receive response
    var recv_buf: [2048]u8 = undefined;
    const msg = try socket.receive(init.io, recv_buf[0..]);
    std.debug.print("Received {d} bytes\n\n", .{msg.data.len});

    // Parse and display response
    dnss.parseResponse(msg.data);
}
