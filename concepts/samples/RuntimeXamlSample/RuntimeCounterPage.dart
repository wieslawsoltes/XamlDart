class RuntimeCounterPage extends StatelessWidget {
  const RuntimeCounterPage({super.key});

  static const xaml = r'''
  <Scaffold>
    <AppBar title="{bind path=title}" />
    <Padding padding="16">
      <Column>
        <Text data="{bind path=count}" />
        <Row>
          <ElevatedButton onPressed="{wire method=increment}">
            <Text data="+" />
          </ElevatedButton>
          <ElevatedButton onPressed="{wire method=decrement}" enabled="{bind path=canDecrement}">
            <Text data="-" />
          </ElevatedButton>
        </Row>
        <Row>
          <Text data="Name" />
          <Expanded>
            <TextField text="{bind path=name mode=TwoWay}" />
          </Expanded>
        </Row>
      </Column>
    </Padding>
  </Scaffold>
  ''';

  @override
  Widget build(BuildContext context) {
    final vm = CounterVM();
    final adapter = CounterBindingAdapter();
    return FxRuntime.fromXaml(xaml: xaml, viewModel: vm, adapter: adapter);
  }
}
