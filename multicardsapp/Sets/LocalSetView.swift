import SwiftUI

struct LocalSetView: View{
    @State private var starred = false
    @Binding var set: CardSet
    @State private var showSheet = false
    @Environment(LocalSetsManager.self) var localSetsManager: LocalSetsManager
    @Environment(SetsManager.self) var setsManager: SetsManager
    func export() -> String{
        var text = ""
        let headers = set.convertToColumns().map(\.name)
        text.append(headers.joined(separator: "\t")+"\n")
        for card in set.cards {
            text.append(headers.map{card.sides[$0] ?? ""}.joined(separator: "\t")+(card == set.cards.last ? "" : "\n"))
        }
        return text
    }
    var body: some View{
        NavigationStack{
            Form{
                Section("Info"){
                    Text("Made by "+set.formattedCreator)
                    if let safeTags = set.tags, !safeTags.isEmpty{
                        ScrollView(.horizontal){
                            HStack{
                                ForEach(Array(safeTags), id: \.self){ tag in
                                    Text(tag)
                                        .padding(5)
                                        .background(RoundedRectangle(cornerRadius: 10).fill(accent))
                                        .foregroundStyle(.black)
                                }
                            }
                        }
                    }else{
                        Text("No tags")
                            .foregroundStyle(.secondary)
                    }
                }
                .listRowBackground(back)
                Section("Table") {
                    HStack{
                        Spacer()
                        
                        ScrollView(.vertical) {
                            LazyVStack(spacing: 0, pinnedViews: []) {
                                // Header
                                HStack(spacing: 0) {
                                    ForEach(set.cards.sides, id: \.self) { key in
                                        if key != set.cards.sides[0] {
                                            Divider()
                                        }
                                        
                                        Text(key)
                                            .bold()
                                            .frame(minWidth: 100)
                                            .padding(.horizontal, 8)
                                    }
                                }
                                .padding(.vertical, 8)
                                
                                Rectangle()
                                    .fill(Color(.systemGray3))
                                    .frame(height: 3)
                                
                                // Card rows
                                ForEach(set.cards) { card in
                                    HStack(spacing: 0) {
                                        ForEach(set.cards.sides, id: \.self) { key in
                                            if key != set.cards.sides[0] {
                                                Divider()
                                            }
                                            
                                            Text(card.sides[key] ?? "")
                                                .frame(minWidth: 100)
                                                .padding(.horizontal, 8)
                                        }
                                    }
                                    .padding(.vertical, 4)
                                    
                                    Divider()
                                }
                            }
                            .padding()
                        }
                        Spacer()
                    }
                }
                .listRowBackground(back)
            }
            .toolbar(){
                ToolbarItem(placement: .topBarTrailing){
                    NavigationLink{
                        PlayView(cards: set.cards)
                    }label: {
                        Image(systemName: "play")
                    }
                }
                ToolbarItem(placement: .topBarTrailing){
                    Menu{
                        Button("Edit set"){
                            showSheet = true
                        }
                        if set.isPublic{
                            Button("Set to private"){
                                set.isPublic = false
                                localSetsManager.sync()
                                localSetsManager.deleteSet(set)
                                setsManager.getSets()
                            }
                        }else{
                            Button("Set to public"){
                                set.isPublic = true
                                localSetsManager.sync()
                                setsManager.postSet(set)
                                setsManager.getSets()
                            }
                        }
                    }label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
//                if set.isPublic{
                    ToolbarItem(placement: .topBarTrailing){
//                        ShareLink(item: URL(string: "https://multicards.phyotp.dev/#/set/"+set.id.uuidString)!){
//                            Image(systemName: "square.and.arrow.up")
//                        }
                        
                        ShareLink(item: export()){
                            Image(systemName: "square.and.arrow.up")
                        }
                    }
//                }
            }
            .navigationTitle(set.name)
            .unifiedBackground()
        }
        .sheet(isPresented: $showSheet){
            EditSetView(set: $set)
        }
    }
}
