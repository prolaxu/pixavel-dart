import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_php_renderer/config/app_config.dart';
import 'package:flutter_php_renderer/providers/store_manager.dart';
import 'package:flutter_php_renderer/utils/helpers.dart';
import 'package:flutter_php_renderer/utils/huge_icon_resolver.dart';
import 'package:flutter_php_renderer/engine/store_action_executor.dart';
import 'package:flutter_php_renderer/utils/expression_resolver.dart';
import 'package:flutter_php_renderer/utils/item_mapping.dart';
import 'package:flutter_php_renderer/utils/route_utils.dart';
import 'package:hugeicons/hugeicons.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('JsonHelpers parses int JSON numbers as doubles', () {
    expect(JsonHelpers.asDouble(4), 4.0);
    expect(JsonHelpers.asDouble(12), 12.0);
    expect(JsonHelpers.asDouble(null), isNull);
  });

  test('HugeIconResolver maps JSON icon names to Hugeicons', () {
    expect(
      HugeIconResolver.resolve('Home01'),
      HugeIcons.strokeRoundedHome01,
    );
    expect(
      HugeIconResolver.resolve('Search01'),
      HugeIcons.strokeRoundedSearch01,
    );
    expect(HugeIconResolver.resolve('UnknownIcon'), isNull);
  });

  test('RouteUtils matches parameterized routes', () {
    expect(
      RouteUtils.matchesPath('/products/:id', '/products/42'),
      isTrue,
    );
    expect(
      RouteUtils.matchesPath('/products/:id', '/products'),
      isFalse,
    );
    expect(
      RouteUtils.extractParams('/products/:id', '/products/42'),
      {'id': '42'},
    );
  });

  test('RouteUtils strips query strings from route paths', () {
    expect(
      RouteUtils.pathOnly('/search?category=Electronics'),
      '/search',
    );
    expect(
      RouteUtils.parseQueryParameters('/search?category=Electronics'),
      {'category': 'Electronics'},
    );
  });

  test('AppConfig resolves routes with query and path params', () async {
    final config = await AppConfig.loadFromAsset('assets/app_structure.json');

    final searchMatch = config.matchRoute('/search?category=Fashion');
    expect(searchMatch, isNotNull);
    expect(searchMatch!.path, '/search');
    expect(searchMatch.parameters['category'], 'Fashion');

    final productMatch = config.matchRoute('/products/99');
    expect(productMatch, isNotNull);
    expect(productMatch!.path, '/products/99');
    expect(productMatch.parameters['id'], '99');
  });

  test('addToCart merges duplicate product lines', () {
    final storeManager = StoreManager();
    storeManager.initializeStores({
      'cart': {
        'state': {'items': []},
        'computed': {
          'count': {
            'op': 'listSum',
            'path': 'items',
            'field': 'quantity',
          },
        },
      },
    });

    const action = {
      'type': 'addToCart',
      'store': 'cart',
      'item': {
        'product_id': '7',
        'title': 'Laptop Stand',
        'price': 57.6,
        'price_label': 'रू57.60',
        'quantity': 1,
        'image': 'https://example.com/a.jpg',
      },
    };

    StoreActionExecutor.execute(action, storeManager);
    StoreActionExecutor.execute(action, storeManager);

    final items = storeManager.listValue('cart', 'items');
    expect(items.length, 1);
    expect(items.first['quantity'], 2);
    expect(storeManager.getStore('cart')?.state['count'], 2);
  });

  test('cart summary computes tax shipping and grand total', () {
    final storeManager = StoreManager();
    storeManager.initializeStores({
      'cart': {
        'state': {'items': []},
        'computed': {
          'subtotalAmount': {
            'op': 'listProductSumAmount',
            'path': 'items',
            'priceField': 'price',
            'quantityField': 'quantity',
          },
          'total': {
            'op': 'formatAmount',
            'sourceField': 'subtotalAmount',
            'prefix': 'रू',
            'decimals': 2,
          },
          'taxAmount': {
            'op': 'percentageOfField',
            'sourceField': 'subtotalAmount',
            'percent': 13,
          },
          'tax': {
            'op': 'formatAmount',
            'sourceField': 'taxAmount',
            'prefix': 'रू',
            'decimals': 2,
          },
          'shipping': {
            'op': 'constantFormatted',
            'value': 4.99,
            'prefix': 'रू',
            'decimals': 2,
          },
          'grandTotal': {
            'op': 'sumAmountFields',
            'fields': ['subtotalAmount', 'taxAmount'],
            'add': 4.99,
            'prefix': 'रू',
            'decimals': 2,
          },
        },
      },
    });

    StoreActionExecutor.execute(
      {
        'type': 'addToCart',
        'store': 'cart',
        'item': {
          'product_id': '1',
          'title': 'Widget',
          'price': '100.00',
          'quantity': 2,
        },
      },
      storeManager,
    );

    final cart = storeManager.getStore('cart')!.state;
    expect(cart['total'], 'रू200.00');
    expect(cart['tax'], 'रू26.00');
    expect(cart['shipping'], 'रू4.99');
    expect(cart['grandTotal'], 'रू230.99');
  });

  test('ExpressionResolver resolves item bindings in api URLs', () {
    final storeManager = StoreManager();

    final url = ExpressionResolver.resolveValue(
      '/wishlist/{{item.id}}',
      storeManager: storeManager,
      itemData: {'id': 7, 'product_id': 3},
    );

    expect(url, '/wishlist/7');
  });

  test('ExpressionResolver returns native store values for full bindings', () {
    final storeManager = StoreManager();
    storeManager.initializeStores({
      'cart': {
        'state': {
          'items': [
            {'product_id': '1', 'title': 'Phone', 'price': 10, 'quantity': 2},
          ],
        },
      },
    });

    final items = ExpressionResolver.resolveValue(
      '{{store.cart.items}}',
      storeManager: storeManager,
    );

    expect(items, isA<List>());
    expect((items as List).length, 1);
  });

  test('ItemMapping resolves plain and templated item fields', () {
    const item = {
      'id': '42',
      'title': 'Wireless Headphones',
      'price_label': 'रू99.99',
      'image': 'https://example.com/img.jpg',
    };

    final mapped = ItemMapping.mapItem(item, {
      'title': 'title',
      'subtitle': 'price_label',
      'image': 'image',
      'route': '/products/{{id}}',
    });

    expect(mapped['title'], 'Wireless Headphones');
    expect(mapped['subtitle'], 'रू99.99');
    expect(mapped['image'], 'https://example.com/img.jpg');
    expect(mapped['route'], '/products/42');
  });

  test('Environment.resolveApiUrl avoids duplicate /api prefix', () {
    final env = Environment(
      name: 'test',
      apiBaseUrl: 'http://localhost:8000/api',
      showDebugBanner: false,
    );

    expect(
      env.resolveApiUrl('/api/search?q=test'),
      'http://localhost:8000/api/search?q=test',
    );
    expect(
      env.resolveApiUrl('/api/products/featured'),
      'http://localhost:8000/api/products/featured',
    );
    expect(
      env.resolveApiUrl('/search?q=test'),
      'http://localhost:8000/api/search?q=test',
    );
    expect(
      env.resolveApiUrl('http://example.com/data'),
      'http://example.com/data',
    );
  });

  test('AppConfig loads stores from route definitions', () async {
    final config = await AppConfig.loadFromAsset('assets/app_structure.json');

    expect(config.initialRoute, '/home');
    expect(config.routes, isNotEmpty);

    final storeManager = StoreManager();
    storeManager.initializeStores(config.getAllStores());

    expect(storeManager.getStore('cart'), isNotNull);
  });
}
