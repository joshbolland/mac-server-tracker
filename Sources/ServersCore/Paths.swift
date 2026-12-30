import Foundation

extension String {
    var lastPathComponent: String { (self as NSString).lastPathComponent }
    var deletingLastPathComponent: String { (self as NSString).deletingLastPathComponent }
    var deletingPathExtension: String { (self as NSString).deletingPathExtension }
}
