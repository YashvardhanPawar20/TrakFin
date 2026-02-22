//
//  TrakFinWidget.swift
//  TrakFinWidget
//
//  Created by Yashvardhan on 26/01/26.
//

import WidgetKit
import SwiftUI

struct TrakFinWidgetEntry: TimelineEntry {
    let date: Date
    let title: String
    let amount: String
    let category: String
    let isSynced: Bool
    let timeAgo: String
}

struct Provider: TimelineProvider {
    let sharedDefaults = UserDefaults(suiteName: "group.com.trakfin.app")
    
    func placeholder(in context: Context) -> TrakFinWidgetEntry {
        TrakFinWidgetEntry(
            date: Date(),
            title: "Coffee at Starbucks",
            amount: "₹300",
            category: "Food",
            isSynced: true,
            timeAgo: "Just now"
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (TrakFinWidgetEntry) -> ()) {
        let entry = getEntry()
        completion(entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TrakFinWidgetEntry>) -> ()) {
        let entry = getEntry()
        let timeline = Timeline(entries: [entry], policy: .atEnd)
        completion(timeline)
    }
    
    private func getEntry() -> TrakFinWidgetEntry {
        let title = sharedDefaults?.string(forKey: "last_expense_title") ?? "Tap mic to add"
        let amount = sharedDefaults?.string(forKey: "last_expense_amount") ?? ""
        let category = sharedDefaults?.string(forKey: "last_expense_category") ?? ""
        let isSynced = sharedDefaults?.bool(forKey: "last_expense_synced") ?? true
        let timeAgo = sharedDefaults?.string(forKey: "last_expense_time") ?? ""
        
        return TrakFinWidgetEntry(
            date: Date(),
            title: title,
            amount: amount,
            category: category,
            isSynced: isSynced,
            timeAgo: timeAgo
        )
    }
}

struct TrakFinWidgetEntryView : View {
    var entry: Provider.Entry
    @Environment(\.widgetFamily) var family
    
    // TrakFin cyan color
    let primaryColor = Color(red: 0, green: 0.78, blue: 0.82)
    let backgroundColor = Color(red: 0.08, green: 0.08, blue: 0.08)
    
    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 0) {
                // Left side - Last Expense Info (3/4 of widget)
                VStack(alignment: .leading, spacing: 4) {
                    // Title
                    Text(entry.title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)
                        .lineLimit(2)
                    
                    HStack(spacing: 6) {
                        // Amount
                        if !entry.amount.isEmpty {
                            Text(entry.amount)
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(primaryColor)
                        }
                        
                        // Sync Status Badge
                        if !entry.amount.isEmpty {
                            HStack(spacing: 2) {
                                Image(systemName: entry.isSynced ? "checkmark.circle.fill" : "clock.fill")
                                    .font(.system(size: 8))
                                Text(entry.isSynced ? "Synced" : "Pending")
                                    .font(.system(size: 9, weight: .medium))
                            }
                            .foregroundColor(entry.isSynced ? .green : .orange)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                Capsule()
                                    .fill((entry.isSynced ? Color.green : Color.orange).opacity(0.2))
                            )
                        }
                    }
                    
                    // Time ago
                    if !entry.timeAgo.isEmpty {
                        Text(entry.timeAgo)
                            .font(.system(size: 10))
                            .foregroundColor(.gray)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 12)
                .padding(.vertical, 10)
                
                // Right side - Mic Button (1/4 of widget)
                Link(destination: URL(string: "trakfin://voice")!) {
                    ZStack {
                        // Gradient background
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color(red: 0.36, green: 1, blue: 1),
                                primaryColor,
                                Color(red: 0, green: 0.81, blue: 0.82)
                            ]),
                            startPoint: UnitPoint(x: 0, y: 0),
                            endPoint: UnitPoint(x: 1, y: 1)
                        )
                        
                        // Mic icon
                        Image(systemName: "mic.fill")
                            .font(.system(size: 28, weight: .medium))
                            .foregroundColor(.white)
                            .shadow(color: .black.opacity(0.2), radius: 2, x: 1, y: 2)
                    }
                    .frame(width: geometry.size.width * 0.28)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .padding(6)
                }
            }
            .background(backgroundColor)
        }
    }
}

struct TrakFinWidget: Widget {
    let kind: String = "TrakFinWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            if #available(iOS 17.0, *) {
                TrakFinWidgetEntryView(entry: entry)
                    .containerBackground(Color(red: 0.08, green: 0.08, blue: 0.08), for: .widget)
            } else {
                TrakFinWidgetEntryView(entry: entry)
                    .background(Color(red: 0.08, green: 0.08, blue: 0.08))
            }
        }
        .configurationDisplayName("TrakFin")
        .description("Quick access to add expenses by voice")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

struct TrakFinWidget_Previews: PreviewProvider {
    static var previews: some View {
        TrakFinWidgetEntryView(entry: TrakFinWidgetEntry(
            date: Date(),
            title: "Coffee at Starbucks",
            amount: "₹300",
            category: "Food",
            isSynced: true,
            timeAgo: "2m ago"
        ))
        .previewContext(WidgetPreviewContext(family: .systemMedium))
    }
}
