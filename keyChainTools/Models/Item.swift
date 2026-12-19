//
//  Item.swift
//  keyChainTools
//
//  Created by xiaoliang on 2026/12/20.
//

import Foundation

struct Item: Identifiable, Codable, Equatable {
    var id: UUID
    var timestamp: Date

    init(id: UUID = UUID(), timestamp: Date) {
        self.id = id
        self.timestamp = timestamp
    }
}
