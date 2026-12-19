//
//  Item.swift
//  keyChainTools
//
//  Created by xiaoliang on 2026/12/20.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
