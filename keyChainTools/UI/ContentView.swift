//
//  ContentView.swift
//  keyChainTools
//
//  Created by xiaoliang on 2026/12/20.
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: ItemStore

    var body: some View {
        NavigationView {
            List {
                ForEach(store.items) { item in
                    NavigationLink {
                        Text("Item at \(item.timestamp.formatted(date: .numeric, time: .standard))")
                    } label: {
                        Text(item.timestamp.formatted(date: .numeric, time: .standard))
                    }
                }
                .onDelete(perform: deleteItems)
            }
            .navigationTitle("Items")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    EditButton()
                }
                ToolbarItem {
                    Button(action: addItem) {
                        Label("Add Item", systemImage: "plus")
                    }
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    private func addItem() {
        withAnimation {
            store.add(Item(timestamp: Date()))
        }
    }

    private func deleteItems(offsets: IndexSet) {
        withAnimation {
            store.delete(at: offsets)
        }
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
            .environmentObject(ItemStore())
    }
}
