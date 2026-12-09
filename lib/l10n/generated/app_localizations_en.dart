// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get groupExpenseMapTitle => 'Spending map';

  @override
  String get groupExpenseMapSubtitle => 'See expenses by time and location';

  @override
  String get groupExpenseMapLoadError =>
      'Could not load the group\'s expenses.';

  @override
  String get groupExpenseMapRetry => 'Try again';

  @override
  String get groupExpenseMapEmpty => 'This group has no expenses to replay.';

  @override
  String get groupExpenseMapNoCoordinates =>
      'The group\'s expenses have no coordinates yet. You can still replay the amounts.';

  @override
  String get groupExpenseMapUnavailable =>
      'The map is unavailable on this device. You can still view the expense timeline.';

  @override
  String get groupExpenseMapSpent => 'Total spent at this step';

  @override
  String get groupExpenseMapReady => 'Ready to replay';

  @override
  String get groupExpenseMapUnlocatedStep => 'Expense without coordinates';

  @override
  String get groupExpenseMapPinnedStep => 'Location pinned on the map';

  @override
  String get groupExpenseMapPlay => 'Play expenses';

  @override
  String get groupExpenseMapPause => 'Pause';

  @override
  String get groupExpenseMapReplay => 'Replay from the start';

  @override
  String get groupExpenseMapPrevious => 'Previous expense';

  @override
  String get groupExpenseMapNext => 'Next expense';

  @override
  String get groupExpenseMapChooseArea => 'Choose area';

  @override
  String get groupExpenseMapAllAreas => 'All areas';

  @override
  String get groupExpenseMapPeriod => 'Select period';

  @override
  String get groupExpenseMapAllTime => 'All time';

  @override
  String groupExpenseMapYear(int year) {
    return 'Year $year';
  }

  @override
  String groupExpenseMapAreaNumber(int number) {
    return 'Area $number';
  }

  @override
  String groupExpenseMapAreaSummary(int count, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count expenses',
      one: '1 expense',
    );
    return '$_temp0 · $amount';
  }

  @override
  String groupExpenseMapProgress(int step, int total) {
    return 'Step $step of $total';
  }

  @override
  String get settings => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get vietnamese => 'Vietnamese';

  @override
  String get english => 'English';

  @override
  String get appearance => 'Appearance';

  @override
  String get light => 'Light';

  @override
  String get dark => 'Dark';

  @override
  String get system => 'System';

  @override
  String get currency => 'Currency';

  @override
  String get vnd => 'VND';

  @override
  String get usd => 'USD';

  @override
  String exchangeRateUpdated(String rate) {
    return 'Exchange rate updated: $rate';
  }

  @override
  String get updating => 'Updating';

  @override
  String get update => 'Update';

  @override
  String get profile => 'Profile';

  @override
  String get user => 'User';

  @override
  String get dateJoinedLabel => 'Date joined';

  @override
  String joined(String date) {
    return 'Joined: $date';
  }

  @override
  String friends(int count) {
    return '$count Friends';
  }

  @override
  String get groups => 'Groups';

  @override
  String get changeEmail => 'Change login email';

  @override
  String get feedback => 'Feedback';

  @override
  String get deleteAccount => 'Delete account';

  @override
  String get logout => 'Logout';

  @override
  String get deleteAccountQuestion => 'Delete account?';

  @override
  String get deleteAccountWarning =>
      'This action will delete your account from Meme. You will not be able to log in again with this account.';

  @override
  String get deleteAccountNote =>
      'If you only want to leave the app temporarily, choose Logout instead of deleting your account.';

  @override
  String get enterCurrentPassword => 'Enter current password';

  @override
  String get cancel => 'Cancel';

  @override
  String get pleaseEnterPassword => 'Please enter your current password';

  @override
  String get accountNotFound => 'Current account not found';

  @override
  String get deleteAccountError =>
      'Could not delete account. Please check your password or log in again.';

  @override
  String get goodMorning => 'Good morning';

  @override
  String get goodAfternoon => 'Good afternoon';

  @override
  String get goodEvening => 'Good evening';

  @override
  String get noTransactionsToday =>
      'You haven\'t added any transactions today.';

  @override
  String receivedToday(String amount) {
    return 'Received $amount today';
  }

  @override
  String spentToday(String amount) {
    return 'Spent $amount today';
  }

  @override
  String get you => 'You';

  @override
  String get recentTransactions => 'Recent Transactions';

  @override
  String transactionCount(int count) {
    return '$count transactions';
  }

  @override
  String get noTransactions => 'No transactions yet';

  @override
  String get addFirstTransaction =>
      'Add your first transaction to start tracking';

  @override
  String get login => 'Login';

  @override
  String get register => 'Register';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get forgotPassword => 'Forgot password?';

  @override
  String get dontHaveAccount => 'Don\'t have an account? ';

  @override
  String get alreadyHaveAccount => 'Already have an account? ';

  @override
  String get welcomeBack => 'Welcome back 👋';

  @override
  String get loginSubtitle =>
      'Log in to continue saving photos, notes and your spending.';

  @override
  String get appSlogan => 'Save spending moments in a funner, more real way.';

  @override
  String get pleaseEnterPasswordLogin => 'Please enter password';

  @override
  String get pleaseEnterName => 'Please enter display name';

  @override
  String get createNewAccount => 'Create new account ✨';

  @override
  String get registerSlogan =>
      'Start saving spending moments in a funner, more real way.';

  @override
  String get joinMeme => 'Join Meme';

  @override
  String get registerSubtitle =>
      'Create a profile to manage spending, save photos and connect with friends.';

  @override
  String get displayName => 'Display name';

  @override
  String get username => 'Username';

  @override
  String get usernameTaken =>
      'This username is already in use. Please choose another.';

  @override
  String get usernameSaveFailed =>
      'Could not save the username. Please try again.';

  @override
  String get usernameSetupPending =>
      'Registration is temporarily unavailable while username setup is pending.';

  @override
  String get usernameNetworkError =>
      'Could not reach the registration service. Check your connection and try again.';

  @override
  String get usernameHint => 'Use 3-20 characters: lowercase, numbers, . or _';

  @override
  String get passwordHint => 'Password minimum 6 characters';

  @override
  String get currentBalance => 'Current Balance';

  @override
  String get totalIncome => 'Total Income';

  @override
  String get totalExpense => 'Total Expense';

  @override
  String get streak => 'Streak';

  @override
  String daysStreak(int count) {
    return '$count Days';
  }

  @override
  String get streakLevel1 => 'Top Legend 🏆';

  @override
  String get streakLevel2 => 'Fire Master 🔥';

  @override
  String get streakLevel3 => 'Super Streak ⚡';

  @override
  String get streakLevel4 => 'Growing Fast 🌱';

  @override
  String get streakLevel5 => 'Start Streak ✨';

  @override
  String get personalBudget => 'Personal Budget';

  @override
  String get budgetTitle => 'Personal Budget';

  @override
  String get budgetSubtitle => 'Create themes and set money goals';

  @override
  String get budgetNote =>
      'Default categories like Food, Shopping, Transport will have no limits. Budgets here are personal themes created by you.';

  @override
  String get budgetOverview => 'Budget Overview';

  @override
  String monthYear(int month, int year) {
    return 'Month $month $year';
  }

  @override
  String get overLimit => 'Over target';

  @override
  String remainingAmount(String amount) {
    return 'Remaining $amount';
  }

  @override
  String get budgetGoal => 'Goal';

  @override
  String get usedAmount => 'Used';

  @override
  String get deleteBudgetQuestion => 'Delete budget?';

  @override
  String deleteBudgetWarning(String name) {
    return 'Delete the budget “$name”? Transactions will be kept.';
  }

  @override
  String get delete => 'Delete';

  @override
  String budgetDeleted(String name) {
    return 'Deleted \"$name\"';
  }

  @override
  String get noBudgetThemes => 'No budget themes';

  @override
  String get noBudgetThemesSubtitle =>
      'Create a theme like Picnic, Buy iPad or Travel to set a separate money goal.';

  @override
  String get personalThemes => 'Personal Themes';

  @override
  String get trackSpentVsGoal => 'Track spent amount versus goal';

  @override
  String get monthly => 'Monthly';

  @override
  String get daily => 'Daily';

  @override
  String get weekly => 'Weekly';

  @override
  String get biweekly => 'Bi-weekly';

  @override
  String get yearly => 'Yearly';

  @override
  String get custom => 'Custom';

  @override
  String get total => 'Total';

  @override
  String get category => 'Category';

  @override
  String get allSpending => 'All spending';

  @override
  String get syncFromCategory => 'Sync from category';

  @override
  String get budgetNameLabel => 'Budget Name';

  @override
  String get budgetNameHint => 'e.g., Daily spending';

  @override
  String get budgetAmountLabel => 'Budget Amount';

  @override
  String get period => 'Period';

  @override
  String get budgetType => 'Budget Type';

  @override
  String get color => 'Color';

  @override
  String get icon => 'Icon';

  @override
  String get createBudget => 'Create Budget';

  @override
  String get addBudget => 'Add Budget';

  @override
  String get editBudget => 'Edit Budget';

  @override
  String get cancelLabel => 'Cancel';

  @override
  String get pleaseEnterBudgetName => 'Please enter budget name';

  @override
  String get pleaseEnterBudgetAmount => 'Please enter budget amount';

  @override
  String get budgetAmountPositive => 'Budget amount must be greater than 0';

  @override
  String get cannotCreateBudget =>
      'Could not create the budget. Please try again.';

  @override
  String get budgetNameAlreadyExists =>
      'A budget with this name already exists.';

  @override
  String get budgetNotFound => 'Budget not found.';

  @override
  String get budgetUpdated => 'Budget updated';

  @override
  String get budgetUnchanged => 'No changes to update';

  @override
  String get cannotUpdateBudget =>
      'Could not update the budget. Please try again.';

  @override
  String cannotDeleteBudget(String error) {
    return 'Could not delete budget: $error';
  }

  @override
  String get budgetAnalysis => 'Budget analysis';

  @override
  String get deleteBudget => 'Delete budget';

  @override
  String loadBudgetError(String error) {
    return 'Load budget error:\n$error';
  }

  @override
  String get budgetHistory => 'Budget History';

  @override
  String get average => 'Average';

  @override
  String get overBudget => 'Over budget';

  @override
  String get bestPeriod => 'Best period';

  @override
  String get worstPeriod => 'Worst period';

  @override
  String get periodCount => 'Period count';

  @override
  String get budgetCashFlowChartTitle => 'Income and spending trends';

  @override
  String get budgetInactiveInPeriod =>
      'The budget was not active in this period.';

  @override
  String get compareOverPeriods => 'Compare over periods';

  @override
  String get cycleEndsToday => 'Ends today';

  @override
  String get cycleEndsTomorrow => 'Ends tomorrow';

  @override
  String cycleDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return '$_temp0 left';
  }

  @override
  String cycleMonthsLeft(int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: '$months months',
      one: '1 month',
    );
    return '$_temp0 left';
  }

  @override
  String cycleMonthsDaysLeft(int months, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: '$months months',
      one: '1 month',
    );
    String _temp1 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return '$_temp0 $_temp1 left';
  }

  @override
  String cycleEndsOn(String date) {
    return 'Ends $date';
  }

  @override
  String cycleEndedOn(String date) {
    return 'Ended $date';
  }

  @override
  String cycleStartsOn(String date) {
    return 'Starts $date';
  }

  @override
  String get budgetChartLimit => 'Limit';

  @override
  String get budgetLimitLegend => 'Budget limit';

  @override
  String get withinBudgetLegend => 'Within budget';

  @override
  String get overBudgetLegend => 'Over budget';

  @override
  String get periodDetail => 'Period detail';

  @override
  String get currentPeriod => 'Current';

  @override
  String remainingLabel(String amount) {
    return 'Remaining: $amount';
  }

  @override
  String budgetLimitLabel(String amount) {
    return 'Budget: $amount';
  }

  @override
  String get overBudgetWarning => 'Over budget';

  @override
  String get budgetNamePreview => 'Budget Name';

  @override
  String get forgotPasswordTitle => 'Forgot Password';

  @override
  String get forgotPasswordInstruction =>
      'Enter your registered email to receive a password reset link.';

  @override
  String get recoveryPassword => 'Recover Password';

  @override
  String get recoveryPasswordSubtitle =>
      'The system will send you an email to reset your password.';

  @override
  String get enterEmail => 'Enter email';

  @override
  String get recoveryEmailSent => 'Password recovery email sent';

  @override
  String get couldNotSendRecoveryEmail => 'Could not send recovery email';

  @override
  String get sendRecoveryEmail => 'Send recovery email';

  @override
  String get backToLogin => 'Back to login';

  @override
  String get editProfile => 'Edit Profile';

  @override
  String get name => 'Name';

  @override
  String get saveChanges => 'Save changes';

  @override
  String get profileUpdated => 'Profile updated successfully';

  @override
  String get profileUpdateFailed => 'Failed to update profile';

  @override
  String get changeEmailTitle => 'Change login email';

  @override
  String get changeEmailSubtitle =>
      'Update the email used to log into your account';

  @override
  String get currentEmail => 'Current Email';

  @override
  String get unknown => 'Unknown';

  @override
  String get newEmailInfo => 'New email information';

  @override
  String get newEmail => 'New Email';

  @override
  String get enterNewEmail => 'Enter your new email';

  @override
  String get enterPasswordToConfirm => 'Enter password to confirm';

  @override
  String get changeEmailNotice =>
      'To protect your account, you need to re-enter your current password before changing your login email.';

  @override
  String get updateEmail => 'Update Email';

  @override
  String get invalidEmail => 'Invalid new email';

  @override
  String get emailSameAsCurrent => 'New email is the same as current email';

  @override
  String get emailChangedSuccessfully => 'Login email changed successfully';

  @override
  String get feedbackTitle => 'Feedback';

  @override
  String get sendFeedback => 'Send Feedback';

  @override
  String get feedbackSubtitle =>
      'Share your thoughts, suggestions or bug reports to make Meme better.';

  @override
  String get yourEmail => 'Your email';

  @override
  String get emailPrefilledNote =>
      'This email is pre-filled from your account.';

  @override
  String get yourFeedback => 'Your feedback *';

  @override
  String get feedbackHint =>
      'Share ideas, report bugs or suggest new features...';

  @override
  String get sending => 'Sending...';

  @override
  String get invalidEmailGeneric => 'Invalid email';

  @override
  String get pleaseEnterFeedback => 'Please enter your feedback';

  @override
  String feedbackTooLong(int count) {
    return 'Feedback cannot exceed $count characters';
  }

  @override
  String get feedbackEmailSubject => 'Feedback from Meme app';

  @override
  String feedbackEmailBody(
      String name, String username, String email, String message) {
    return 'Hello Admin,\n\nYou have just received a new feedback from the Meme app.\n\nSender information:\n- Name: $name\n- Username: $username\n- Email: $email\n\nFeedback content:\n$message\n\n---\nThis email was automatically generated from the Feedback screen of the Meme app.';
  }

  @override
  String get feedbackSentEmail => 'Opened email app to send feedback to admin';

  @override
  String get feedbackSaved =>
      'Feedback saved. Email app could not be opened on this device.';

  @override
  String feedbackError(String error) {
    return 'Could not send feedback: $error';
  }

  @override
  String get friendsTitle => 'Friends';

  @override
  String get friendsSearchHint => 'Search friends...';

  @override
  String get noFriends => 'No friends yet';

  @override
  String get noFriendsSubtitle =>
      'Add friends to share spending and join groups.';

  @override
  String get addFriend => 'Add Friend';

  @override
  String get deleteFriendQuestion => 'Delete Friend?';

  @override
  String deleteFriendWarning(String name) {
    return 'Are you sure you want to remove $name from your friends list?';
  }

  @override
  String get deleteFriendGroupsNote =>
      'This person will still appear in groups you share. To remove them from a group, open that group and edit members or leave the group.';

  @override
  String friendDeleted(String name) {
    return 'Removed $name from friends';
  }

  @override
  String get addFriendTitle => 'Add Friend';

  @override
  String get addFriendSearchHint => 'Enter username or email...';

  @override
  String get noUsersFound => 'No users found';

  @override
  String get searchUserError => 'Error occurred while searching';

  @override
  String get sendFriendRequestFailed => 'Failed to send friend request';

  @override
  String get addFriendHintFind => 'Find friends by username to connect';

  @override
  String get addFriendHintExactUsername =>
      'Enter the exact username of the friend you want to add';

  @override
  String get addFriendHintTrackExpense =>
      'Connect and track shared expenses together';

  @override
  String get sendFriendRequest => 'Add';

  @override
  String requestSent(String name) {
    return 'Friend request sent to $name';
  }

  @override
  String alreadyFriends(String name) {
    return 'You are already friends with $name';
  }

  @override
  String get requestPending => 'Pending';

  @override
  String get friendRequests => 'Friend Requests';

  @override
  String get friendRequestsReceivedTab => 'Received';

  @override
  String get friendRequestsSentTab => 'Sent';

  @override
  String get noFriendRequests => 'No pending requests';

  @override
  String get noSentFriendRequests => 'No sent requests';

  @override
  String get noFriendRequestsReceivedSubtitle =>
      'When other Meme users send you friend requests, they will appear here.';

  @override
  String get noFriendRequestsSentSubtitle =>
      'Friend requests you sent will appear here.';

  @override
  String sentRequestToUsername(String username) {
    return 'Request sent to @$username';
  }

  @override
  String get requestPendingStatus => 'Pending';

  @override
  String get friendBadgeInvitationSent => 'Invitation sent';

  @override
  String get friendBadgeAlreadyFriendsLabel => 'Friends';

  @override
  String get friendRequestCancelled => 'Friend request withdrawn';

  @override
  String get accept => 'Accept';

  @override
  String get decline => 'Decline';

  @override
  String requestAccepted(String name) {
    return 'Accepted friend request from $name';
  }

  @override
  String requestDeclined(String name) {
    return 'Declined friend request from $name';
  }

  @override
  String get groupsTitle => 'Groups';

  @override
  String get noGroups => 'No groups yet';

  @override
  String get noGroupsSubtitle =>
      'Create a group to manage shared spending with friends.';

  @override
  String get createGroup => 'Create Group';

  @override
  String get createVerb => 'Create';

  @override
  String membersCount(int count) {
    return '$count members';
  }

  @override
  String get deleteGroupQuestion => 'Delete Group?';

  @override
  String deleteGroupWarning(String name) {
    return 'Are you sure you want to delete group \"$name\"?';
  }

  @override
  String get contribution => 'Contribution';

  @override
  String get goal => 'Goal';

  @override
  String get noGroupTransactions => 'No group transactions yet';

  @override
  String get addGroupTransaction => 'Add Group Transaction';

  @override
  String get editGroup => 'Edit Group';

  @override
  String get leaveGroup => 'Leave';

  @override
  String get leaveGroupQuestion => 'Leave Group?';

  @override
  String leaveGroupWarning(String name) {
    return 'Are you sure you want to leave \"$name\"?';
  }

  @override
  String get groupName => 'Group Name';

  @override
  String get groupNameHint => 'Enter group name';

  @override
  String get description => 'Description';

  @override
  String get descriptionHint => 'Enter group description (optional)';

  @override
  String get contributionGoal => 'Contribution Goal';

  @override
  String get contributionGoalHint => 'Set a goal amount (optional)';

  @override
  String get members => 'Members';

  @override
  String get addMembers => 'Add Members';

  @override
  String selectedCount(int count) {
    return '$count selected';
  }

  @override
  String get groupSaved => 'Group saved successfully';

  @override
  String get groupCreated => 'Group created successfully';

  @override
  String get currentUserNotFound => 'Current user not found';

  @override
  String get groupNoMembersToContribute => 'Group has no members to contribute';

  @override
  String get youAreNotMember => 'You are no longer a member of this group';

  @override
  String get addContribution => 'Add Contribution';

  @override
  String get selectMember => 'Select Member';

  @override
  String get youAreContributingFor => 'You are contributing for';

  @override
  String get amount => 'Amount';

  @override
  String get enterValidAmount => 'Please enter a valid amount';

  @override
  String get canOnlyAddForSelf => 'You can only add contribution for yourself';

  @override
  String get contributionAdded => 'Contribution added';

  @override
  String cannotAddContribution(String error) {
    return 'Could not add contribution: $error';
  }

  @override
  String get saving => 'Saving...';

  @override
  String get confirm => 'Confirm';

  @override
  String get birthday => 'Birthday';

  @override
  String get birthdayOptional => 'Birthday (optional)';

  @override
  String get selectBirthday => 'Select Birthday';

  @override
  String get birthdayUpdatedSuccess => 'Birthday updated successfully!';

  @override
  String get notSet => 'Not set';

  @override
  String get setBirthday => 'Set';

  @override
  String get groupNotFound => 'Group not found';

  @override
  String get group => 'Group';

  @override
  String get groupDetails => 'Group Details';

  @override
  String get groupOwnerShort => 'Owner';

  @override
  String get groupOwner => 'Group Owner';

  @override
  String get groupColor => 'Group Color';

  @override
  String ofAmount(String amount) {
    return 'of $amount';
  }

  @override
  String reachedPercentage(int percentage) {
    return 'Reached $percentage%';
  }

  @override
  String get contributingMembers => 'Contributing Members';

  @override
  String get noMembersYet => 'No members yet';

  @override
  String paidAmount(String amount) {
    return 'Paid $amount';
  }

  @override
  String get groupOptions => 'Group Options';

  @override
  String get editGroupSubtitle => 'Change name, color, goal or members';

  @override
  String get deleteGroup => 'Delete';

  @override
  String get deleteGroupSubtitle => 'Delete this group for all members';

  @override
  String get leaveGroupSubtitle => 'Leave this group';

  @override
  String get deleteGroupConfirmation =>
      'Are you sure you want to delete this group? This action will remove the group for all members.';

  @override
  String get leaveGroupConfirmation =>
      'The amount you contributed from the beginning will remain in the group fund and will not be refunded after you leave. Are you sure you want to leave this group?';

  @override
  String get removeMember => 'Remove Member';

  @override
  String get removeMemberQuestion => 'Remove from group?';

  @override
  String removeMemberConfirmation(String name) {
    return 'The amount contributed by this member from the beginning will remain in the group fund. Are you sure you want to remove \"$name\" from the group?';
  }

  @override
  String get memberRemoved => 'Member removed from group';

  @override
  String cannotRemoveMember(String error) {
    return 'Could not remove member: $error';
  }

  @override
  String get groupDeleted => 'Group deleted';

  @override
  String get youLeftGroup => 'You have left the group';

  @override
  String cannotDeleteGroup(String error) {
    return 'Could not delete group: $error';
  }

  @override
  String cannotLeaveGroup(String error) {
    return 'Could not leave group: $error';
  }

  @override
  String get ownerMustBeInGroup => 'Group owner must always be in the group';

  @override
  String get onlyOwnerCanEditGroup => 'Only the group owner can edit the group';

  @override
  String get groupInfoNotFound => 'Group information not found';

  @override
  String get pleaseEnterGroupName => 'Please enter group name';

  @override
  String get groupNameTooLong => 'Group name must be at most 50 characters';

  @override
  String get pleaseEnterGoalAmount => 'Please enter a goal amount';

  @override
  String get groupUpdated => 'Group updated';

  @override
  String groupUpdateFailedWithError(String error) {
    return 'Failed to update group: $error';
  }

  @override
  String get noPermissionToEditGroup =>
      'You don\'t have permission to edit this group';

  @override
  String get onlyOwnerCanEditNote =>
      'Only the group owner can change information, invite members, or remove members from the group.';

  @override
  String get goalAmount => 'Goal Amount';

  @override
  String goalAmountHintExample(String example) {
    return 'Goal amount, e.g. $example';
  }

  @override
  String get groupMembers => 'Group Members';

  @override
  String get groupMembersNote =>
      'Select friends to invite to the group. Existing members are kept even if they are no longer friends.';

  @override
  String get noMembersOrFriends => 'No members or friends to display';

  @override
  String get currentMember => 'Current member';

  @override
  String get notFriendsAnymore => 'Not friends anymore';

  @override
  String get groupMemberManagementNote =>
      'When adding new members, the group will appear in their account. When unselecting a member, the group will be removed from their group list.';

  @override
  String get gettingLocation => 'Getting location...';

  @override
  String get currentLocationSaved => 'Current location saved';

  @override
  String get noLocation => 'No location';

  @override
  String get skipPhoto => 'Skip photo';

  @override
  String get food => 'Food';

  @override
  String get shopping => 'Shopping';

  @override
  String get transport => 'Transport';

  @override
  String get education => 'Education';

  @override
  String get other => 'Other';

  @override
  String get salary => 'Salary';

  @override
  String get gift => 'Gift';

  @override
  String get entertainment => 'Entertainment';

  @override
  String get private => 'Private';

  @override
  String get everyone => 'Everyone';

  @override
  String get maxAmountDigits => 'Maximum 12 digits';

  @override
  String get addDetails => 'Add details';

  @override
  String get budgetExcessAmount => 'Amount over budget';

  @override
  String get confirmSaveOverBudget =>
      'Do you still want to save this transaction?';

  @override
  String get overBudgetLimitTitle => 'Over budget target';

  @override
  String overBudgetLimitWarning(String name, String limit, String over) {
    return 'This transaction will cause the theme \"$name\" to exceed the target of $limit by about $over. Do you still want to save?';
  }

  @override
  String get saveAnyway => 'Save anyway';

  @override
  String shareType(String type) {
    return 'Type: $type';
  }

  @override
  String shareCategory(String category) {
    return 'Category: $category';
  }

  @override
  String shareAmount(String amount) {
    return 'Amount: $amount';
  }

  @override
  String shareDetails(String details) {
    return 'Details: $details';
  }

  @override
  String sharePrivacy(String privacy) {
    return 'Privacy: $privacy';
  }

  @override
  String get cannotShareNow => 'Cannot share at this time';

  @override
  String get amountLimitExceeded => 'Amount exceeds 12-digit limit';

  @override
  String savedWithOverLimit(String category) {
    return 'Saved, but theme \"$category\" has exceeded target.';
  }

  @override
  String get transactionSavedSuccessfully => 'Transaction saved successfully';

  @override
  String get transactionSaveFailed => 'Failed to save transaction';

  @override
  String get limitLabel => 'Limit';

  @override
  String get retake => 'Retake';

  @override
  String get share => 'Share';

  @override
  String get statsTitle => 'Statistics';

  @override
  String get income => 'Income';

  @override
  String get expense => 'Expense';

  @override
  String get month => 'Month';

  @override
  String get year => 'Year';

  @override
  String get backToThisMonth => 'Back to this month';

  @override
  String get backToThisYear => 'Back to this year';

  @override
  String get selectMonthStats => 'Select stats month';

  @override
  String get current => 'Current';

  @override
  String monthLabel(int month) {
    return 'Month $month';
  }

  @override
  String shortMonth(int month) {
    return 'mo $month';
  }

  @override
  String get selectYearStats => 'Select stats year';

  @override
  String get olderYears => 'Older years';

  @override
  String get newerYears => 'Newer years';

  @override
  String get totalExpenseLabel => 'Total Expense';

  @override
  String get totalIncomeLabel => 'Total Income';

  @override
  String get compareToPreviousMonth => 'vs previous month';

  @override
  String get compareToPreviousYear => 'vs previous year';

  @override
  String get expenseByCategoryMonth => 'Expense by category this month';

  @override
  String get incomeByCategoryMonth => 'Income by category this month';

  @override
  String get expenseByCategoryYear => 'Expense by category this year';

  @override
  String get incomeByCategoryYear => 'Income by category this year';

  @override
  String get noExpenseDataMonth => 'No expense data for this month';

  @override
  String get noIncomeDataMonth => 'No income data for this month';

  @override
  String get noExpenseDataYear => 'No expense data for this year';

  @override
  String get noIncomeDataYear => 'No income data for this year';

  @override
  String get expenseNoChange =>
      'Your spending hasn\'t changed from the previous period.';

  @override
  String get incomeNoChange =>
      'Your income hasn\'t changed from the previous period.';

  @override
  String expenseMore(String percent) {
    return 'You spent $percent% more than the previous period.';
  }

  @override
  String incomeMore(String percent) {
    return 'You received $percent% more than the previous period.';
  }

  @override
  String expenseLess(String percent) {
    return 'You spent $percent% less than the previous period.';
  }

  @override
  String incomeLess(String percent) {
    return 'You received $percent% less than the previous period.';
  }

  @override
  String previousPeriodAmount(String amount) {
    return 'Previous period: $amount';
  }

  @override
  String get categories => 'Categories';

  @override
  String get map => 'Map';

  @override
  String get transactionMap => 'Transaction Map';

  @override
  String get fullScreen => 'Full Screen';

  @override
  String get openFullScreen => 'Open Full Screen';

  @override
  String get fitAllMarkers => 'Fit all markers';

  @override
  String get mapControl => 'Map Control';

  @override
  String get controlling => 'Controlling';

  @override
  String get tapToControlMap => 'Tap to control map';

  @override
  String get tapControllingToDisable =>
      'Tap \"Controlling\" to disable map interaction.';

  @override
  String get recentTransactionsOverview => 'Recent transactions overview.';

  @override
  String get mapEmptyTitle => 'No map data yet';

  @override
  String get mapEmptySubtitle =>
      'New transactions will appear on the map after location access is granted.';

  @override
  String mapSummary(int transactions, int locations) {
    return '$transactions transactions at $locations locations';
  }

  @override
  String mapTransactionsHere(int count) {
    return '$count transactions here';
  }

  @override
  String get expenseDetails => 'Expense Details';

  @override
  String get incomeDetails => 'Income Details';

  @override
  String percentOfTotalExpense(int percent) {
    return '$percent% of total expense';
  }

  @override
  String percentOfTotalIncome(int percent) {
    return '$percent% of total income';
  }

  @override
  String get noUser => 'No user';

  @override
  String loadFeedError(String error) {
    return 'Load feed error:\n$error';
  }

  @override
  String get emptyFeedFriends => 'Friend feed is empty';

  @override
  String get emptyFeedFriendsSubtitle =>
      'When you or your friends share transactions in \"Friends\" mode, posts will appear here.';

  @override
  String get noPostsYet => 'No posts yet';

  @override
  String get youHaveNoPosts => 'You have no posts yet';

  @override
  String userHasNoPosts(String name) {
    return '$name has no posts yet';
  }

  @override
  String get justNow => 'Just now';

  @override
  String minutesAgo(int count) {
    return '${count}m';
  }

  @override
  String hoursAgo(int count) {
    return '${count}h';
  }

  @override
  String daysAgo(int count) {
    return '${count}d';
  }

  @override
  String dateAt(String date) {
    return 'on $date';
  }

  @override
  String get noPhotosInFeed => 'No photos in feed yet';

  @override
  String get allPhotos => 'All photos';

  @override
  String get calendarTransactionsTitle => 'Transaction Calendar';

  @override
  String get selectMonth => 'Select month';

  @override
  String get todayLabel => 'Today';

  @override
  String get dayDetailEmpty => 'No transactions on this day';

  @override
  String get momentViewerEmpty => 'No transactions to display';

  @override
  String get momentViewerSaveVideo => 'Save video to device';

  @override
  String get momentViewerSaveImage => 'Save image to device';

  @override
  String get momentViewerDeleteTransaction => 'Delete transaction';

  @override
  String get momentViewerVideoNoLink => 'This video has no link to save';

  @override
  String get momentViewerImageNoLink =>
      'Icon/category images cannot be saved directly';

  @override
  String get momentViewerSaveVideoSuccess => 'Saved video to device';

  @override
  String get momentViewerSaveImageSuccess => 'Saved image to device';

  @override
  String get momentViewerSaveVideoFailed => 'Failed to save video';

  @override
  String get momentViewerSaveImageFailed => 'Failed to save image';

  @override
  String get momentViewerCannotSaveVideo => 'Cannot save video to device';

  @override
  String get momentViewerCannotSaveImage => 'Cannot save image to device';

  @override
  String get momentViewerDeleteConfirmTitle => 'Delete transaction';

  @override
  String get momentViewerDeleteConfirmMessage =>
      'Are you sure you want to delete this transaction?';

  @override
  String get momentViewerDeleted => 'Transaction deleted';

  @override
  String get momentViewerDeleteFailed => 'Failed to delete transaction';

  @override
  String momentViewerUploadTime(String time, String date) {
    return 'at $time on $date';
  }

  @override
  String get tabHome => 'Home';

  @override
  String get tabStats => 'Stats';

  @override
  String get tabFriends => 'Friends';

  @override
  String get tabBudget => 'Budget';

  @override
  String get tabLoading => 'Loading';

  @override
  String get someone => 'This person';

  @override
  String get manageCategories => 'Categories';

  @override
  String get categoriesExpenseTab => 'Expense';

  @override
  String get categoriesIncomeTab => 'Income';

  @override
  String get addCustomCategory => 'New category';

  @override
  String get categoryNameHint => 'Name (English)';

  @override
  String get categoryTypeLabel => 'Type';

  @override
  String get categoryIconLabel => 'Icon';

  @override
  String get categoryColorLabel => 'Color';

  @override
  String get saveCategory => 'Save category';

  @override
  String get categorySaved => 'Category saved';

  @override
  String get categoryNameRequired => 'Please enter a category name';

  @override
  String get categoryDuplicate => 'You already have a category with this name';

  @override
  String get categoryReserved =>
      'This name is reserved for a built-in category';

  @override
  String get categoryNameTooLong => 'Name is too long (max 50 characters)';

  @override
  String get categorySaveFailed => 'Could not save category';

  @override
  String get deleteCategoryTitle => 'Delete category';

  @override
  String deleteCategoryMessage(String name) {
    return 'Remove \"$name\"? Existing transactions are not deleted.';
  }

  @override
  String get deleteCategoryConfirmAction => 'Delete';

  @override
  String get categoryDeleted => 'Category deleted';

  @override
  String get categoryDeleteFailed => 'Could not delete category';

  @override
  String get categoriesExpenseEmpty =>
      'No custom expense categories yet. Tap + to add one.';

  @override
  String get categoriesIncomeEmpty =>
      'No custom income categories yet. Tap + to add one.';

  @override
  String get builtinCategoriesHeading => 'Default categories';

  @override
  String get yourCategoriesHeading => 'Your categories';

  @override
  String get editCustomCategory => 'Edit category';

  @override
  String get categoryUpdated => 'Category updated';

  @override
  String get categoryUpdateFailed => 'Could not update category';

  @override
  String get categoryNotFound => 'Category no longer exists';

  @override
  String get closeFriends => 'Close friends';

  @override
  String get cameraPermissionRequired => 'Enable camera to use Meme';

  @override
  String get openSettings => 'Open settings';

  @override
  String get noCameraAvailable => 'No camera found';

  @override
  String get dayTab => 'Day';

  @override
  String get monthTab => 'Month';

  @override
  String get expenseLabel => 'Expense';

  @override
  String get incomeLabel => 'Income';

  @override
  String get appIcon => 'App Icon';

  @override
  String get appIconSection => 'App Icon';

  @override
  String get appIconSubtitle =>
      'Customize Meme launcher icon on your home screen';

  @override
  String get appIconPickerSubtitle =>
      'Choose a Meme icon style to display on your phone\'s home screen.';

  @override
  String get appIconClassic => 'Classic Meme';

  @override
  String get appIconClassicDesc => 'The original classic and fun icon style';

  @override
  String get appIconNeon => 'Neon Gold Meme';

  @override
  String get appIconNeonDesc => 'Warm yellow tone, bold and distinctive';

  @override
  String get appIconOcean => 'Ocean Blue Meme';

  @override
  String get appIconOceanDesc => 'Modern blue tone, fresh and vibrant';

  @override
  String get appIconSketch => 'Sketch Notebook Meme';

  @override
  String get appIconSketchDesc =>
      'Cute hand-drawn colored pencil style on notebook paper';

  @override
  String get appIconLuxury => 'Luxury Gold Meme';

  @override
  String get appIconLuxuryDesc =>
      'Premium black leather with metallic gold finish';

  @override
  String get appIconMinimal => 'Minimal Outline Meme';

  @override
  String get appIconMinimalDesc =>
      'Clean and elegant line-art illustration style';

  @override
  String get appIconModern3D => 'Modern 3D Meme';

  @override
  String get appIconModern3DDesc =>
      'Vibrant 3D style featuring the signature meme typography';

  @override
  String get appIconInUse => 'In Use';

  @override
  String appIconChangedSuccess(String name) {
    return 'Changed app icon to \"$name\"';
  }

  @override
  String get appIconChangeFailed => 'Cannot change app icon on this device';

  @override
  String get cameraTheme => 'Camera Theme';

  @override
  String get cameraThemeSection => 'Camera Theme';

  @override
  String get cameraThemeSubtitle =>
      'Customize color style and viewfinder for the camera';

  @override
  String get cameraThemePickerSubtitle =>
      'Customize the viewfinder, shutter button colors, and camera interface to match your style.';

  @override
  String get cameraThemeClassic => 'Classic Meme';

  @override
  String get cameraThemeClassicDesc =>
      'Sleek dark interface with classic emerald neon accent';

  @override
  String get cameraThemeCyber => 'Cyber Neon';

  @override
  String get cameraThemeCyberDesc =>
      'Cyberpunk vibe with radiant purple and electric cyan';

  @override
  String get cameraThemeSunset => 'Sunset Gold';

  @override
  String get cameraThemeSunsetDesc =>
      'Warm twilight atmosphere with luxury amber glow';

  @override
  String get cameraThemeOcean => 'Ocean Breeze';

  @override
  String get cameraThemeOceanDesc =>
      'Deep sapphire blue, refreshing and energetic';

  @override
  String get cameraThemeMatcha => 'Matcha Zen';

  @override
  String get cameraThemeMatchaDesc =>
      'Calming matcha green and natural forest tones';

  @override
  String get cameraThemeAurora => 'Aurora Borealis';

  @override
  String get cameraThemeAuroraDesc =>
      'Mystical northern lights with vibrant teal and purple waves';

  @override
  String get cameraThemeSakura => 'Sakura Pink';

  @override
  String get cameraThemeSakuraDesc =>
      'Sweet and youthful pastel pink with blooming floral hues';

  @override
  String get cameraThemeGalaxy => 'Galaxy Nebula';

  @override
  String get cameraThemeGalaxyDesc =>
      'Deep celestial space with ultraviolet, magenta, and electric blue';

  @override
  String get cameraThemeLava => 'Lava Fire';

  @override
  String get cameraThemeLavaDesc =>
      'Fiery magma with blazing crimson and golden flame accents';

  @override
  String get cameraThemeVaporwave => 'Retro Vaporwave';

  @override
  String get cameraThemeVaporwaveDesc =>
      '80s synthwave energy with neon turquoise, hot magenta, and gold';

  @override
  String cameraThemeChangedSuccess(String name) {
    return 'Applied theme \"$name\"';
  }

  @override
  String get chatBubbleThemeTitle => 'Chat Bubble Theme';

  @override
  String get chatBubbleSuggestions => 'Suggested';

  @override
  String get chatBubbleAppliesToAll =>
      'This bubble style applies to all conversations.';

  @override
  String get chatBubblePreviewMe =>
      'Now you can change your chat bubble style and conversations will get a fresh look. So cool!';

  @override
  String get chatBubblePreviewFriend =>
      'Looks great! I\'m changing my style now too.';

  @override
  String get chatBubbleSave => 'Save';

  @override
  String get chatBubbleCancel => 'Cancel';

  @override
  String friendsCountTitle(int count) {
    return 'Friends ($count)';
  }

  @override
  String get findNewFriends => 'Find friends';

  @override
  String get searchInFriends => 'Search in friends...';

  @override
  String get friendsTabAll => 'All';

  @override
  String get friendsTabClose => 'Close Friends';

  @override
  String get friendsTabRequests => 'Requests';

  @override
  String get sendMessageAction => 'Message';

  @override
  String get addToCloseFriends => 'Add to close friends';

  @override
  String get removeFromCloseFriends => 'Remove from close friends';

  @override
  String addedToCloseFriends(String name) {
    return 'Added $name to close friends ⭐';
  }

  @override
  String removedFromCloseFriends(String name) {
    return 'Removed $name from close friends';
  }

  @override
  String get noMatchingFriends => 'No matching friends found';

  @override
  String get noCloseFriendsYet => 'No close friends yet';

  @override
  String get noCloseFriendsSubtitle =>
      'Tap the star icon next to a friend to add them to close friends';

  @override
  String get typeMessageHint => 'Message...';

  @override
  String get emptyConversationPrompt => '✨ Send the first message or reaction!';

  @override
  String get replyingToSelf => 'Replying to yourself';

  @override
  String replyingToUser(String name) {
    return 'Replying to $name';
  }

  @override
  String replyingToPost(String name) {
    return 'Replying to $name\'s post';
  }

  @override
  String get youRepliedToYourself => 'You replied to yourself';

  @override
  String youRepliedToUser(String name) {
    return 'You replied to $name';
  }

  @override
  String userRepliedToYou(String name) {
    return '$name replied to you';
  }

  @override
  String userRepliedToThemself(String name) {
    return '$name replied to themself';
  }

  @override
  String get activeNow => 'Active now';

  @override
  String activeAgo(String time) {
    return 'Active $time ago';
  }

  @override
  String get offlineStatus => 'Offline';

  @override
  String get feedMessageHint => 'Message...';

  @override
  String get sendReactionTitle => 'React';

  @override
  String get postActivityTitle => 'Activity';

  @override
  String get noPostActivityYet => 'No activity yet!';

  @override
  String get postViewedStatus => 'Viewed!';

  @override
  String get oneNewPost => '1 new post!';

  @override
  String newPostsCount(int count) {
    return '$count new posts!';
  }

  @override
  String get closeFriendBadge => 'Close Friend';

  @override
  String get closeFriendUpdateFailed =>
      'Could not update Close Friend status. Please try again.';

  @override
  String get viewSentRequests => 'View sent requests';

  @override
  String get sentRequestsTitle => 'Sent Requests';

  @override
  String sentRequestsCount(int count) {
    return 'Sent $count requests';
  }

  @override
  String get noSentRequestsYet => 'No sent requests yet!';

  @override
  String get sortDefault => 'Default';

  @override
  String get sortNewestFirst => 'Newest first';

  @override
  String get sortOldestFirst => 'Oldest first';

  @override
  String get sortBy => 'Sort by';

  @override
  String get cancelRequest => 'Cancel';

  @override
  String get requestCancelled => 'Friend request cancelled';

  @override
  String get noFriendRequestsYet => 'No friend requests yet!';

  @override
  String get reply => 'Reply';

  @override
  String get copy => 'Copy';

  @override
  String get copiedToClipboard => 'Message copied';

  @override
  String get unsend => 'Unsend';

  @override
  String get unsendConfirm => 'Recall message?';

  @override
  String get unsendConfirmDesc =>
      'This message will be recalled for everyone in this chat.';

  @override
  String get deleteForMe => 'Delete for me';

  @override
  String get deleteForMeConfirm => 'Delete message for me?';

  @override
  String get deleteForMeConfirmDesc =>
      'This message will only be deleted on your side. Others will still see it.';

  @override
  String get report => 'Report';

  @override
  String get reportMessage => 'Report message';

  @override
  String get reportMessageDesc => 'Why do you want to report this message?';

  @override
  String get reportSpam => 'Spam or harassment';

  @override
  String get reportInappropriate => 'Inappropriate content';

  @override
  String get reportViolence => 'Hate speech or violence';

  @override
  String get reportOther => 'Other reason';

  @override
  String get reportSuccess => 'Thank you. Your report has been submitted.';

  @override
  String get selectReaction => 'Select reaction';

  @override
  String get streakMaintaining => 'Maintaining';

  @override
  String get bestStreakLabel => 'Personal Best';

  @override
  String get avatarCollection => 'Collection';

  @override
  String get daysUnit => 'Days';

  @override
  String get framesUnit => 'Frames';

  @override
  String framesCount(int unlocked, int total) {
    return '$unlocked/$total Frames';
  }

  @override
  String get dailyMemeStreak => 'Daily Meme Streak';

  @override
  String get unlockedStatus => 'Unlocked';

  @override
  String unlockedBadgeCount(int unlocked, int total) {
    return '$unlocked/$total Unlocked';
  }

  @override
  String get hasPostedStreakMotivation =>
      'You posted today. Keep this wonderful momentum going!';

  @override
  String get notPostedStreakMotivation =>
      'Not posted today. Share a moment to maintain your streak!';

  @override
  String get avatarFrameCollectionTitle => 'Avatar Frame Collection';

  @override
  String get currentEquipped => 'Equipped';

  @override
  String get nextMilestone => 'Next Milestone';

  @override
  String daysLeftToUnlock(int count, String frameName) {
    return '$count days left to unlock $frameName';
  }

  @override
  String get allFramesUnlocked => 'All avatar frames unlocked';

  @override
  String get allFramesUnlockedDesc =>
      'Keep maintaining your wonderful moment streak every day!';

  @override
  String needStreakToUnlock(int days, String frameName) {
    return 'Reach a $days-day streak to unlock $frameName frame!';
  }

  @override
  String get streakMilestoneUnlocked => 'New Milestone Unlocked!';

  @override
  String get streakStartedUnlocked => 'Started Keeping Streak Together!';

  @override
  String streakMilestoneDaysLabel(int days) {
    return '$days Days';
  }

  @override
  String get streakMilestoneContinue => 'Continue';

  @override
  String get streakRewardDay1Hint =>
      'Capture moments daily to keep the flame and unlock rewards at 3 days!';

  @override
  String get streakRewardAvatarFrameHint =>
      'Open Streak to claim & equip your new avatar frame!';

  @override
  String get streakRewardCameraThemeHint =>
      'Unlocked Gradient Avatar Frame & Camera Themes to explore!';

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get generalOverview => 'Overview';

  @override
  String get appearanceAndThemes => 'Appearance & Theme';

  @override
  String get systemPreferences => 'System Preferences';

  @override
  String get hapticFeedback => 'Haptic Feedback';

  @override
  String get hapticFeedbackSubtitle =>
      'Gentle vibration on touch & interactions';

  @override
  String get accountAndSupport => 'Account & Support';

  @override
  String get selectThemeMode => 'Select Display Theme';

  @override
  String get selectLanguage => 'Select Language';

  @override
  String get selectCurrency => 'Select Currency';

  @override
  String get themeModeLabel => 'Theme Mode';

  @override
  String get vietnameseDong => 'Vietnamese Dong';

  @override
  String get usDollar => 'US Dollar';

  @override
  String get vndFull => 'VND (₫ • Vietnamese Dong)';

  @override
  String get usdFull => 'USD (\$ • US Dollar)';

  @override
  String get systemDefault => 'System Default';

  @override
  String get systemDefaultLanguage => 'System Default (Auto)';

  @override
  String get conversationsTitle => 'Conversations';

  @override
  String get noConversationsYet => 'No conversations yet';

  @override
  String get startChattingWithFriends =>
      'Message your friends to start chatting';

  @override
  String get newMessage => 'New Message';

  @override
  String get searchConversations => 'Search conversations...';

  @override
  String get markAllAsRead => 'Mark all as read';

  @override
  String get startConversation => 'Start a conversation';

  @override
  String youReactedToMessage(String emoji) {
    return 'You reacted $emoji to message';
  }

  @override
  String friendReactedToMessage(String name, String emoji) {
    return '$name reacted $emoji to message';
  }

  @override
  String repliedToPostSnippet(String text) {
    return 'Replied to post: $text';
  }

  @override
  String get isTyping => 'Typing...';

  @override
  String youPrefix(String text) {
    return 'You: $text';
  }

  @override
  String taggedYouInPost(String name) {
    return '$name mentioned you in a post';
  }

  @override
  String get tagFriends => 'Tag friends';

  @override
  String get startTypingToTag => 'Type @ to tag friends';

  @override
  String get viewTaggedProfile => 'View profile';

  @override
  String get messageFriend => 'Message';

  @override
  String streakDayCount(int count) {
    return '$count days';
  }

  @override
  String get friendRequestSent => 'Request Sent';

  @override
  String get messageRecalled => 'Message recalled';

  @override
  String get recallTimeExpired =>
      'The 15-minute window to recall this message has expired';

  @override
  String get privateCannotTagFriends => 'Cannot tag friends in private mode';

  @override
  String get closeFriendsTagOnly =>
      'Can only tag friends in your Close Friends list';

  @override
  String get privacySection => 'Privacy';

  @override
  String get activeStatusTitle => 'Active Status';

  @override
  String get activeStatusSubtitle =>
      'When off, friends cannot see when you are active and you will not see their active status either.';

  @override
  String get chooseWhoCanSeeActive => 'Choose who can see when you\'re active';

  @override
  String get activeStatusPublic => 'Public';

  @override
  String get activeStatusPublicDesc =>
      'Anyone on the app can see your activity status.';

  @override
  String get activeStatusFriends => 'Friends';

  @override
  String get activeStatusFriendsDesc =>
      'Friends can see your activity status. You\'ll see each other\'s activity status only if both of you set it to active.';

  @override
  String get activeStatusNoOne => 'No one';

  @override
  String get activeStatusNoOneDesc =>
      'No one can see your activity status, and you cannot see the activity status of friends.';

  @override
  String get rewindTitle => 'Meme Rewind';

  @override
  String get rewindMemories => 'Spending Memories';

  @override
  String get rewindSelectPeriod => 'Select Period';

  @override
  String get rewindWeek => 'Week';

  @override
  String get rewindMonth => 'Month';

  @override
  String get rewindQuarter => 'Quarter';

  @override
  String get rewindYear => 'Year';

  @override
  String get rewindThisWeek => 'This Week';

  @override
  String get rewindThisMonth => 'This Month';

  @override
  String get rewindThisQuarter => 'This Quarter';

  @override
  String get rewindThisYear => 'This Year';

  @override
  String get rewindOverviewTitle => 'This Period\'s Journey';

  @override
  String get rewindOverviewSubtitle => 'How did this time go for you?';

  @override
  String get rewindTotalExpense => 'Total Spending';

  @override
  String get rewindTotalIncome => 'Total Income';

  @override
  String get rewindTotalTransactions => 'Transactions';

  @override
  String get rewindBalance => 'Remaining Balance';

  @override
  String rewindSpentMore(String percent) {
    return 'You spent $percent% more than last period';
  }

  @override
  String rewindSpentLess(String percent) {
    return 'You spent $percent% less than last period';
  }

  @override
  String get rewindSpentEqual => 'Spending was similar to last period';

  @override
  String get rewindSpentGentleUp =>
      'You spent a little more than the previous period';

  @override
  String get rewindSpentGentleDown =>
      'You were more economical than the previous period';

  @override
  String get rewindCategoryTitle => 'Where did your money go?';

  @override
  String get rewindCategorySubtitle =>
      'Categories that took most of your spending';

  @override
  String get rewindTopCategory => 'Top Category';

  @override
  String get rewindStreakTitle => 'Your Active Streak';

  @override
  String rewindStreakDays(int count) {
    return '$count days in a row';
  }

  @override
  String rewindStreakSubtitle(int count) {
    return 'You recorded spending consistently for $count days';
  }

  @override
  String get rewindStreakStarter => 'Just getting started, keep it up!';

  @override
  String get rewindStreakZero => 'Start a new streak today!';

  @override
  String get rewindTopExpensesTitle => 'Most Memorable Expenses';

  @override
  String get rewindTopExpensesSubtitle =>
      'Top largest spendings in this period';

  @override
  String get rewindBiggestDayTitle => 'Highest Spending Day';

  @override
  String rewindBiggestDaySubtitle(String date) {
    return '$date was your highest spending day';
  }

  @override
  String rewindTransactionsOnDay(int count) {
    return '$count transactions on this day';
  }

  @override
  String get rewindDailySpendingDistribution => 'Daily spending distribution';

  @override
  String get rewindMomentsTitle => 'Spending Moments';

  @override
  String get rewindMomentsSubtitle =>
      'Money is more than just numbers. These are the moments behind your spending.';

  @override
  String get rewindHighlightTitle => 'Your Period Highlight';

  @override
  String get rewindHighlightDominantTitle => 'Dominant Category';

  @override
  String rewindHighlightDominantDesc(String category, String percent) {
    return '$category accounted for $percent% of your total spending.';
  }

  @override
  String get rewindHighlightPeakDayTitle => 'Peak Spending Day';

  @override
  String rewindHighlightPeakDayDesc(String date, String percent) {
    return 'On $date, you spent $percent% of your total spending for this period.';
  }

  @override
  String get rewindHighlightBiggestExpenseTitle => 'Memorable Expense';

  @override
  String rewindHighlightBiggestExpenseDesc(String category) {
    return 'Your largest expense was on $category.';
  }

  @override
  String get rewindDaysThisWeek => 'Days this week';

  @override
  String get rewindDaysRecentInPeriod => 'Recent 7 days in period';

  @override
  String get rewindComparisonTitle => 'This Period vs Previous';

  @override
  String get rewindComparisonSubtitle => 'How are your habits evolving?';

  @override
  String get rewindSummaryTitle => 'This is your journey ✨';

  @override
  String get rewindSummarySubtitle => 'A memorable chapter with Meme App';

  @override
  String get rewindSaveCard => 'Save Image';

  @override
  String get rewindShareCard => 'Share';

  @override
  String get rewindSeeYouNext => 'See you in the next Rewind ❤️';

  @override
  String get rewindEmptyTitle => 'No transactions in this period yet';

  @override
  String get rewindEmptySubtitle =>
      'Start logging your spendings so Meme Rewind can tell your story!';

  @override
  String get rewindSaveSuccess => 'Saved image to gallery!';

  @override
  String get rewindShareText => 'Check out my spending journey on Meme App! ✨';

  @override
  String get rewindThisPeriod => 'This period';

  @override
  String get rewindPreviousPeriod => 'Previous period';

  @override
  String rewindTransactionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions',
      one: '1 transaction',
    );
    return '$_temp0';
  }

  @override
  String get rewindLargestExpense => 'Largest Expense';

  @override
  String rewindDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String rewindActiveDaysInPeriod(int count, String period) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active days in $period',
      one: '1 active day in $period',
    );
    return '$_temp0';
  }

  @override
  String get groupBadge => 'Group';

  @override
  String get groupChat => 'Group Chat';

  @override
  String groupMembersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members',
      one: '1 member',
    );
    return '$_temp0';
  }

  @override
  String get everyoneActive => 'Everyone is active';

  @override
  String groupActiveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active now',
      one: '1 active now',
    );
    return '$_temp0';
  }

  @override
  String get onePersonActive => '1 active now';

  @override
  String get groupChatOpen => 'Group Chat';

  @override
  String systemGroupCreated(String name, String group) {
    return '$name created group \"$group\"';
  }

  @override
  String systemGroupMemberAdded(String name, String member) {
    return '$name added $member to the group';
  }

  @override
  String systemGroupMemberLeft(String name) {
    return '$name left the group';
  }

  @override
  String systemGroupExpenseLogged(String name, String amount, String category) {
    return '$name shared spending of $amount for \"$category\"';
  }

  @override
  String postToGroup(String name) {
    return 'Group: $name';
  }

  @override
  String get groupSpendingVisibleNote =>
      'Group members can view spending amount';

  @override
  String groupAudience(String name) {
    return 'Group: $name';
  }

  @override
  String shortDaysStreak(int count) {
    return '$count Days';
  }

  @override
  String get tabAll => 'All';

  @override
  String get tabUnread => 'Unread';

  @override
  String get tabGroups => 'Groups';

  @override
  String get createStory => 'Add story';

  @override
  String get whatAreYouThinking => 'What\'s on your mind?';

  @override
  String activeMinutesAgo(int minutes) {
    return 'Active ${minutes}m ago';
  }

  @override
  String activeHoursAgo(int hours) {
    return 'Active ${hours}h ago';
  }

  @override
  String newMessagesCount(int count) {
    return '$count new messages';
  }

  @override
  String get shareNote => 'Share a note...';

  @override
  String get yourNote => 'Your note';

  @override
  String get newNote => 'New note';

  @override
  String get shareVerb => 'Share';

  @override
  String get deleteNote => 'Delete note';

  @override
  String get noteSharedSuccess => 'Note shared';

  @override
  String get noteDeletedSuccess => 'Note deleted';

  @override
  String get sendDirectMessage => 'Send message';

  @override
  String get youRepliedToTheirNote => 'You replied to their note';

  @override
  String userRepliedToYourNote(String name) {
    return '$name replied to your note';
  }

  @override
  String sharedWithAudience(String audience) {
    return 'Shared with $audience';
  }

  @override
  String get audiencePublic => 'Public';

  @override
  String get audienceFriends => 'Friends';

  @override
  String get expiresIn24Hours => 'Expires in 24 hours';

  @override
  String expiresInHours(int hours) {
    return 'Expires in $hours hours';
  }

  @override
  String get shareNewNote => 'Share a new note';

  @override
  String get cameraThemeLockedNotice =>
      'Reach a 3-day streak to unlock this camera theme!';

  @override
  String get cameraThemeStreakRequirement => '3-day streak';

  @override
  String cameraThemeStreakBanner(int days, int current) {
    return 'Reach a $days-day streak to unlock all camera themes (Current: $current days)';
  }

  @override
  String cameraThemeUnlockedBanner(int current) {
    return 'You have unlocked all camera themes with a $current-day streak! 🔥';
  }

  @override
  String streakProgressFraction(int current, int total) {
    return '$current/$total days';
  }

  @override
  String get draftPrefix => 'Draft: ';

  @override
  String get browseTransactionsTitle => 'Browse Transactions';

  @override
  String get browseTransactionsSearchHint =>
      'Notes, categories, accounts, amount...';

  @override
  String get timeFilterLabel => 'Time';

  @override
  String get timeFilterAll => 'All';

  @override
  String get timeFilterToday => 'Today';

  @override
  String get timeFilterLast7Days => 'Last 7 days';

  @override
  String get timeFilterThisMonth => 'This month';

  @override
  String get timeFilterLastMonth => 'Last month';

  @override
  String get timeFilterThisYear => 'This year';

  @override
  String get typeFilterAll => 'All';

  @override
  String get typeFilterExpense => 'Expenses';

  @override
  String get typeFilterIncome => 'Income';

  @override
  String get allCategories => 'Categories';

  @override
  String get noTransactionsFound => 'No transactions found';

  @override
  String get groupFinancialOverview => 'Group Fund & Finance';

  @override
  String get groupFundBalanceAndProgress => 'Actual balance & progress';

  @override
  String get groupFundRemaining => 'Remaining fund balance';

  @override
  String get groupFundSurplus => 'Surplus';

  @override
  String get groupFundDeficit => 'Deficit';

  @override
  String get groupTotalContributed => 'Contributed';

  @override
  String get groupTotalSpent => 'Spent';

  @override
  String get groupGoal => 'Goal';

  @override
  String get groupGoalProgress => 'Fund goal progress';

  @override
  String get groupExpenseHistory => 'Group expense history';

  @override
  String get groupNoExpensesYet => 'No group expenses yet';

  @override
  String get groupNoExpensesDesc => 'Shared group expenses will appear here';

  @override
  String groupExpenseExceedsBalance(String balance) {
    return 'Expense exceeds current group fund balance ($balance)';
  }

  @override
  String get groupFundDeposit => 'Deposit to group fund';

  @override
  String get groupDepositSuccess => 'Deposited to group fund';

  @override
  String groupBalanceShort(String amount) {
    return 'Bal: $amount';
  }

  @override
  String groupSpentShort(String amount) {
    return 'Spent: $amount';
  }

  @override
  String get member => 'Member';

  @override
  String get groupFundCategory => 'Group Fund';

  @override
  String get momentDetails => 'Moment Details';

  @override
  String get notFriendsGroupPostNotice =>
      'You and the author are not friends, so you cannot view this post on the Feed. Here are the moment details shared in the group:';

  @override
  String get groupExpense => 'Group expense';

  @override
  String spentReason(String reason) {
    return 'Purpose: $reason';
  }

  @override
  String spentBy(String name) {
    return 'Spent by: $name';
  }

  @override
  String get seeAll => 'See all';

  @override
  String get groupStatsContributionAndExpense => 'Contribution & Expense Stats';

  @override
  String get groupStatsFundFlowSubtitle => 'Group fund flow & overview';

  @override
  String groupContributionCount(int count) {
    return '$count contributions';
  }

  @override
  String groupExpenseCount(int count) {
    return '$count expenses';
  }

  @override
  String get groupFundUsageRatio => 'Fund usage ratio';

  @override
  String groupSurplusWithAmount(String amount) {
    return 'Surplus $amount';
  }

  @override
  String groupDeficitWithAmount(String amount) {
    return 'Deficit $amount';
  }

  @override
  String groupSpentPercent(String percent) {
    return 'Spent $percent%';
  }

  @override
  String groupRemainingPercent(String percent) {
    return 'Remaining $percent%';
  }

  @override
  String get groupTopSpendingCategories => 'Top fund spending categories';

  @override
  String get groupActivitiesAndTransactions => 'Fund Activities & Transactions';

  @override
  String groupFilterAllWithCount(int count) {
    return 'All ($count)';
  }

  @override
  String groupFilterContributedWithCount(int count) {
    return 'Contributed ($count)';
  }

  @override
  String groupFilterSpentWithCount(int count) {
    return 'Spent ($count)';
  }

  @override
  String get groupNoContributionsYet => 'No contributions yet';

  @override
  String get groupNoFundTransactionsYet => 'No fund transactions yet';

  @override
  String get groupNoContributionsDesc =>
      'Contributions to the group fund will appear here';

  @override
  String get groupNoFundTransactionsDesc =>
      'Group contributions and expenses will appear here';

  @override
  String groupMemberSurplus(String amount) {
    return 'Surplus: +$amount';
  }

  @override
  String groupMemberDeficit(String amount) {
    return 'Overspent: -$amount';
  }

  @override
  String get editTransaction => 'Edit transaction';

  @override
  String get editTransactionSuccess => 'Transaction updated successfully';

  @override
  String get editTransactionFailed => 'Failed to update transaction';

  @override
  String get photoCaption => 'Photo caption';

  @override
  String get photoCaptionHint => 'Add caption to show on photo...';

  @override
  String get photoCaptionSub =>
      'Text sticker displayed on moment photo (supports @tag)';

  @override
  String get aiAnalyzing => 'Finding a category…';

  @override
  String get expenseNote => 'Transaction note';

  @override
  String get expenseNoteHint => 'Detailed note for your expense record...';

  @override
  String get expenseNoteSub =>
      'Saved in transaction record, not shown on photo';

  @override
  String get editAmount => 'Amount';

  @override
  String get selectCategory => 'Select category';

  @override
  String get seeMore => 'See more';

  @override
  String get collapse => 'Collapse';

  @override
  String get taggedFriendsTitle => 'Tagged friends';

  @override
  String get tagFriendAction => '+ Tag friend';

  @override
  String get scanReceipt => 'Scan receipt';

  @override
  String get photoMoment => 'Moment';

  @override
  String get alignReceiptInFrame => 'Align receipt within frame';

  @override
  String get scanningReceipt => 'Scanning receipt...';

  @override
  String get receiptExtracted => 'Receipt extracted';

  @override
  String get receiptSummedNotice => 'Automatically summed from receipt items';

  @override
  String get viewReceiptDetails => 'View receipt details';

  @override
  String receiptItemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
    );
    return '$_temp0';
  }

  @override
  String get merchantStore => 'Store / Merchant name';

  @override
  String get lineItemsList => 'Item list';

  @override
  String get ocrScanButton => 'Scan Bill OCR';

  @override
  String get noReceiptDetected => 'No receipt content detected';

  @override
  String get receiptSummaryTitle => 'OCR Receipt Details';

  @override
  String get confirmPassword => 'Confirm password';

  @override
  String get passwordRequirementHint =>
      'Minimum 6 characters, including lowercase, uppercase, numbers, and special characters.';

  @override
  String get passwordNeedsLetterAndNumber =>
      'Password must be at least 6 characters, including lowercase, uppercase, numbers, and special characters';

  @override
  String get pleaseConfirmPassword => 'Please re-enter your password';

  @override
  String get passwordsDoNotMatch => 'Passwords do not match';

  @override
  String passwordStrengthTitle(String label) {
    return 'Password strength: $label';
  }

  @override
  String get passwordStrengthNone => 'No password entered';

  @override
  String get passwordStrengthWeak => 'Weak';

  @override
  String get passwordStrengthMedium => 'Medium';

  @override
  String get passwordStrengthStrong => 'Strong';

  @override
  String get passwordDescEmpty =>
      'Password needs lowercase, uppercase, numbers, and special characters.';

  @override
  String get passwordDescTooShort =>
      'Minimum 6 characters, with lowercase, uppercase, numbers, and special characters.';

  @override
  String get passwordDescMedium =>
      'Valid password. Add length (8+ chars) to make it stronger.';

  @override
  String get passwordDescStrong =>
      'Strong password with uppercase, lowercase, numbers, and special characters.';

  @override
  String get passwordDescNeedBoth =>
      'Must include lowercase, uppercase, numbers, and special characters.';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get pleaseEnterEmail => 'Please enter email';

  @override
  String get pleaseEnterUsername => 'Please enter username';

  @override
  String get invalidUsername =>
      'Username must be 3-20 lowercase letters, numbers, dots or underscores';

  @override
  String get passwordMinLength => 'Password must be at least 6 characters';

  @override
  String get createPollTitle => 'Create Poll';

  @override
  String get pollQuestionLabel => 'Question';

  @override
  String get pollQuestionHint => 'Enter poll question...';

  @override
  String get pollOptionsLabel => 'Options';

  @override
  String pollOptionHint(int index) {
    return 'Option $index';
  }

  @override
  String get addPollOption => 'Add option';

  @override
  String get createPollAction => 'Create Poll';

  @override
  String get voteAction => 'Vote';

  @override
  String get changeVoteAction => 'Change vote';

  @override
  String votersCount(int count) {
    return '$count voters';
  }

  @override
  String youSelectedOptionsCount(int count) {
    return '$count selected';
  }

  @override
  String get viewOptionVoters => 'View voters';

  @override
  String votesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count votes',
      one: '1 vote',
    );
    return '$_temp0';
  }

  @override
  String pollOptionsCount(int count) {
    return '$count options';
  }

  @override
  String votersForOptionTitle(String option) {
    return 'Voted for \"$option\"';
  }

  @override
  String get noVotersYet => 'No votes for this option yet';

  @override
  String get pollQuestionEmptyError => 'Please enter a question';

  @override
  String get pollMinOptionsError => 'At least 2 options are required';

  @override
  String get pollDuplicateOptionsError => 'Duplicate options are not allowed';

  @override
  String get pollEmptyOptionError => 'Options cannot be empty';

  @override
  String get pollSelectAtLeastOneError =>
      'Please select at least 1 option to vote';

  @override
  String get pollAttachmentLabel => 'Poll';

  @override
  String get homeWidgets => 'Home Screen Widgets';

  @override
  String get homeWidgetsSubtitle =>
      'Explore widget types and learn how to add them to your Home Screen';

  @override
  String get homeWidgetsIntroTitle => 'Meme App Widgets';

  @override
  String get homeWidgetsIntroSubtitle =>
      'Track spending and photo moments instantly on your phone\'s Home Screen.';

  @override
  String get availableWidgetsSection => 'AVAILABLE WIDGETS';

  @override
  String get statsWidgetTitle => 'Meme - Expense Stats';

  @override
  String get statsWidgetSize => '4 × 2 (Rectangle)';

  @override
  String get statsWidgetDesc =>
      'Visually displays a donut chart of monthly expense categories, total spending, and percentage change compared to last month.';

  @override
  String get statsWidgetTapHint =>
      'Tap the widget to quickly open the Stats tab.';

  @override
  String get calendarWidgetTitle => 'Meme - Photo Calendar';

  @override
  String get calendarWidgetSize => '4 × 4 (Large Square)';

  @override
  String get calendarWidgetDesc =>
      'View a monthly visual grid of daily spending photos, your active streak (🔥), and a quick financial summary.';

  @override
  String get calendarWidgetTapHint =>
      'Tap the widget to quickly open the Calendar screen.';

  @override
  String get momentWidgetTitle => 'Meme - Recent Moments';

  @override
  String get momentWidgetSize => '2 × 2 (Compact Square)';

  @override
  String get momentWidgetDesc =>
      'Displays your latest spending photo moment and group transactions with a streak badge (🔥) and income/expense indicator.';

  @override
  String get momentWidgetTapHint => 'Tap the widget to quickly open Meme Home.';

  @override
  String get widgetSetupGuideSection => 'HOW TO ADD WIDGETS TO HOME SCREEN';

  @override
  String get widgetStep1Title => 'Go to Home Screen';

  @override
  String get widgetStep1Desc => 'Return to your phone\'s main home screen.';

  @override
  String get widgetStep2Title => 'Press and hold empty space';

  @override
  String get widgetStep2Desc =>
      'Touch and hold an empty area on your home screen for 1-2 seconds.';

  @override
  String get widgetStep3Title => 'Select Widgets';

  @override
  String get widgetStep3Desc =>
      'Tap the Widgets icon that appears at the bottom of the screen.';

  @override
  String get widgetStep4Title => 'Find Meme & Drag widget';

  @override
  String get widgetStep4Desc =>
      'Search for \"Meme\", select the Stats or Calendar widget, and drag it to your desired spot.';

  @override
  String get widgetSyncTitle => 'Auto Sync & Battery Friendly';

  @override
  String get widgetSyncDesc =>
      '• Widgets update automatically when you add, edit, or delete transactions in the app.\n• Smart caching ensures instant photo loading without battery drain.';

  @override
  String get thisMonthLabel => 'This Month';

  @override
  String get previewExpenseLabel => 'Spent';

  @override
  String get previewTxnCountLabel => 'Txns';

  @override
  String get previewIncomeLabel => 'Income';

  @override
  String get previewCategoriesSample => '• 55% Food  • 25% Shopping';

  @override
  String get previewMonthSample => 'April 2026';

  @override
  String get widgetExpenseLabel => 'Expense';

  @override
  String get widgetTransactionsLabel => 'Transactions';

  @override
  String get widgetIncomeLabel => 'Income';

  @override
  String get widgetNoTransactions => 'No transactions yet';

  @override
  String get previewMomentGroupSample => 'Best Friends Group';

  @override
  String get previewMomentCaptionSample => 'Morning coffee with team ☕';

  @override
  String get widgetFrameTitle => 'Widget Frame';

  @override
  String get widgetFrameSubtitle =>
      'Customize vibrant gradient borders for your Home Screen widget';

  @override
  String get changeWidgetFrame => 'Change widget frame';

  @override
  String get cropSquareTitle => 'Square Crop';

  @override
  String get cropRotateLeft => 'Rotate Left';

  @override
  String get cropRotateRight => 'Rotate Right';

  @override
  String get cropFlipHorizontal => 'Flip H';

  @override
  String get cropFlipVertical => 'Flip V';

  @override
  String get cropReset => 'Reset';

  @override
  String get cropDone => 'Done';

  @override
  String get cropFailed => 'Unable to crop image. Please try again!';

  @override
  String activeGroupsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active groups',
      one: '1 active group',
    );
    return '$_temp0';
  }

  @override
  String get groupFundBalance => 'Fund balance';

  @override
  String get groupFundSpent => 'Spent';

  @override
  String groupGoalWithAmount(String amount) {
    return 'Goal: $amount';
  }

  @override
  String groupFundGoalWithAmount(String amount) {
    return 'Fund goal: $amount';
  }

  @override
  String get newGroupDefaultName => 'New group name';

  @override
  String get noGoalSetYet => 'No goal set';

  @override
  String get groupInfoTitle => 'Group Information';

  @override
  String get groupOwnerYou => 'You (Owner)';

  @override
  String groupYouAndFriends(int count) {
    return 'You + $count friends';
  }

  @override
  String get unsavedChangesLabel => 'Unsaved';

  @override
  String get profileChangesSaved => 'Changes saved';

  @override
  String get discardProfileChangesTitle => 'Discard unsaved changes?';

  @override
  String get discardProfileChangesMessage => 'Your unsaved edits will be lost.';

  @override
  String get keepEditingProfile => 'Keep editing';

  @override
  String get discardProfileChanges => 'Discard changes';

  @override
  String get cropAvatarTitle => 'Crop Avatar';

  @override
  String get tapToChangePhoto => 'Tap to change avatar';

  @override
  String get changePhoto => 'Change photo';

  @override
  String get personalInfo => 'Personal Information';

  @override
  String get displayNameLabel => 'Display Name';

  @override
  String get displayNameHint => 'Enter your display name';

  @override
  String get displayNameHelper =>
      'This name will be shown to your friends and group expenses.';

  @override
  String get usernameLabel => 'Username';

  @override
  String get usernameReadOnlyHelper =>
      'Username is your unique account handle.';

  @override
  String get emailLabel => 'Login Email';

  @override
  String get changeEmailAction => 'Edit';

  @override
  String get categoryPreviewTitle => 'Category Preview';

  @override
  String get categoryPreviewSubtitle => 'Real-time look and feel in the app';

  @override
  String totalCategoriesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count categories',
      one: '1 category',
    );
    return '$_temp0';
  }

  @override
  String customCategoriesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count custom',
      one: '1 custom',
    );
    return '$_temp0';
  }

  @override
  String builtinCategoriesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count built-in',
      one: '1 built-in',
    );
    return '$_temp0';
  }

  @override
  String get createCategoryAction => 'New Category';

  @override
  String get searchCategoriesHint => 'Search categories...';

  @override
  String get noMatchingCategories => 'No matching categories found';

  @override
  String allCategoriesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count total',
      one: '1 total',
    );
    return '$_temp0';
  }

  @override
  String get streakFlameActiveToday => 'Flame ignited today! 🔥';

  @override
  String get streakFlamePendingToday => 'Flame pending today';

  @override
  String get streakFlameKeepHint =>
      'Log 1 expense or moment before 23:59 to keep the flame!';

  @override
  String get streakWeeklyTracker => 'This Week\'s Activity';

  @override
  String get streakLevelTitle => 'Flame Tier';

  @override
  String get streakHowItWorksTitle => 'How Streaks Work';

  @override
  String get streakRule1 =>
      'Log at least 1 expense or photo moment every single day.';

  @override
  String get streakRule2 =>
      'Streak levels up automatically with each consecutive day.';

  @override
  String get streakRule3 =>
      'Unlock legendary Avatar frames and exclusive camera themes!';

  @override
  String get equipFrameAction => 'Equip This Frame';

  @override
  String get equippedFrameStatus => 'Equipped';

  @override
  String lockedFrameStatus(int days) {
    return 'Unlocks at $days days';
  }

  @override
  String get tryOnFrameTitle => 'Avatar Frame Chamber';

  @override
  String streakDaysRemaining(int days) {
    return '$days days left to unlock';
  }

  @override
  String get streakConsecutiveSubtitle => 'Consecutive active days';

  @override
  String get dailyStreakHeader => 'STREAK';

  @override
  String get completedTodayStatus => 'Completed today';

  @override
  String get pendingTodayStatus => 'Pending today';

  @override
  String streakGoalLabel(int days) {
    return 'Goal: $days days 🎯';
  }

  @override
  String streakUnlockFrameGoal(int days) {
    return 'Unlock frame: $days days 🎯';
  }

  @override
  String get todayDayLabel => 'Today';

  @override
  String get streakDaysInARow => 'days streak 🔥';

  @override
  String get photobooth => 'Photobooth';

  @override
  String get photoboothAll => 'All';

  @override
  String get photoboothEmpty => 'No matching frames yet.';

  @override
  String photoboothFrameCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count frames',
      one: '1 frame',
    );
    return '$_temp0';
  }

  @override
  String get photoboothThemeFilm => 'Film & Vintage';

  @override
  String get photoboothThemeCute => 'Cute & Pastel';

  @override
  String get photoboothThemeLove => 'Love & Friends';

  @override
  String get photoboothThemeCelebration => 'Holidays & Birthdays';

  @override
  String get photoboothThemePersonality => 'Personality & Memes';

  @override
  String get photoboothThemeComments => 'Trending Comments';

  @override
  String get photoboothSubtitle =>
      'Choose a frame, capture each slot, and make your moment.';

  @override
  String get photoboothOff => 'No frame';

  @override
  String photoboothGroup(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos',
      one: '1 photo',
    );
    return '$_temp0';
  }

  @override
  String photoboothProgress(int captured, int total) {
    return '$captured/$total';
  }

  @override
  String get photoboothLoadError => 'Could not load frames. Tap to try again.';

  @override
  String get photoboothCaptureError =>
      'Could not compose this photo. Please retry this slot.';

  @override
  String get photoboothReset => 'Start over';

  @override
  String photoboothSlot(int index) {
    return 'Photo slot $index';
  }

  @override
  String get photoboothRetry => 'Try again';

  @override
  String get developmentTeam => 'Development team';

  @override
  String get developmentTeamIntro => 'Meet the people building Meme together.';

  @override
  String get developerLeadRole => 'Lead developer';

  @override
  String get developerLanguageAiRole =>
      'App development, multilingual support and AI development';

  @override
  String get developerDesignAiTestingRole =>
      'UI design, AI development and testing';

  @override
  String get developerBillLogicRole =>
      'Bill recognition system and core app logic';

  @override
  String get developerLinkError =>
      'Could not open this link. Please try again.';

  @override
  String get receiptPhotoMode => 'Photo';

  @override
  String get receiptBillMode => 'Bill';

  @override
  String get receiptVideoMode => 'Video';

  @override
  String get receiptBillHint =>
      'Fit one complete receipt in the frame, then take a photo.';

  @override
  String get receiptReading => 'Scanning receipt…';

  @override
  String get receiptReadText => 'Text read from the receipt';

  @override
  String get receiptRestartRequired =>
      'Receipt scanning is not loaded in this running build. Fully restart the updated app.';

  @override
  String get receiptReviewHint =>
      'Check the amount and category before posting.';

  @override
  String get receiptFailed =>
      'Could not read this receipt. You can enter the details manually.';

  @override
  String get receiptNoText =>
      'No readable text found. Try a clearer photo or enter the details manually.';

  @override
  String get receiptAmountUnknown =>
      'Final amount is unclear. Please enter the amount due.';

  @override
  String get receiptCategoryUnknown =>
      'Category is uncertain. Please choose a category.';

  @override
  String get receiptForeignCurrency =>
      'Automatic amount entry currently supports VND receipts only.';

  @override
  String get receiptCurrencyNotice =>
      'The receipt total is in VND. Check the conversion before entering an amount in another currency.';

  @override
  String get receiptRetry => 'Read again';

  @override
  String get receiptRetake => 'Retake receipt';

  @override
  String receiptDetectedAmount(String amount) {
    return 'Receipt total: $amount';
  }

  @override
  String receiptDetectedCategory(String category) {
    return 'Suggested category: $category';
  }

  @override
  String get receiptCameraError =>
      'Could not capture the receipt. Please try again.';

  @override
  String get aboutMeme => 'About Meme';

  @override
  String get memeThankYouTitle => 'Thanks for choosing Meme!';

  @override
  String get memeThankYouMessage =>
      'Your moments, everyday spending and feedback inspire us to make Meme better every day. Thank you for being part of our story.';

  @override
  String get memeProject => 'The Meme project';

  @override
  String get memeReleases => 'View releases';

  @override
  String get memeReleasesDescription =>
      'Explore app releases and see what is new.';

  @override
  String get memeStarRepo => 'Give Meme a star';

  @override
  String get memeStarRepoDescription =>
      'Visit our GitHub repository. If you enjoy Meme, a star means a lot to the team.';
}
