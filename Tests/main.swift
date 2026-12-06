import Foundation
let data = """
#EXTM3U
#EXTINF:-1 group-title="News, world",Example News
https://example.com/news.m3u8
#EXTINF:-1,Example Sports
sports.m3u8
#EXTINF:-1,Invalid
file:///tmp/test
#EXTINF:-1,Duplicate
https://example.com/news.m3u8
"""
let list = Playlist.parse(data, base: URL(string: "https://example.com/playlist.m3u"))
precondition(list.count == 2)
precondition(list[0].title == "Example News")
precondition(list[1].url.absoluteString == "https://example.com/sports.m3u8")
print("Playlist tests passed")
