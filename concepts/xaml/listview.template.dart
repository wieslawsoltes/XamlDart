ListView.builder(
  itemCount: vm.people.length,
  itemBuilder: (_, i) {
    final Person item = vm.people[i];
    return ListTile(title: Text(item.name), subtitle: Text(item.email));
  },
)