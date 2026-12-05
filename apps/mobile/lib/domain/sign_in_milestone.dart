/// A one-time reward milestone based on lifetime valid sign-in days.
class SignInMilestone {
  const SignInMilestone({
    required this.id,
    required this.days,
    required this.title,
    required this.description,
    required this.rewardKey,
    required this.quantity,
  }) : assert(days > 0),
       assert(quantity > 0);

  final String id;
  final int days;
  final String title;
  final String description;
  final String rewardKey;
  final int quantity;

  Map<String, Object> toJson() => {
    'id': id,
    'days': days,
    'title': title,
    'description': description,
    'rewardKey': rewardKey,
    'quantity': quantity,
  };
}
