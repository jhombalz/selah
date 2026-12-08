class PlanDay {
  final String title, reference;
  const PlanDay(this.title, this.reference);
  String get context =>
      'Read the whole passage around “$title”. Notice who is speaking, who is listening, and what happens before and after. Let the passage shape your response.';
  String get question =>
      'What does this passage show you about God, and how does “$title” connect with your life today?';
  String get prayer =>
      'Bring what you noticed to God in your own words. Give thanks, name an honest question, and ask for help responding faithfully.';
  String get action =>
      'Choose one small response to this passage. Be specific about what you will do and when, then revisit it tomorrow.';
}

class ReadingPlan {
  final String id, title, topic, description;
  final List<PlanDay> days;
  String get reflection => switch (topic) {
        'Jesus' =>
          'Take time to notice Jesus rather than hurrying to a lesson about yourself. What does He say, do, or invite people to see? Bring your first impressions back to the passage. Following Him begins with listening and continues in the ordinary choices of the day.',
        'Prayer' =>
          'You do not have to make your prayer impressive. Begin with what is honestly present: gratitude, distraction, need, or a question. Let today?s passage give words to your conversation with God, and leave a quiet moment to listen before moving on.',
        'Peace' =>
          'You can approach this reading with your concerns still unresolved. Notice the care and invitations expressed in the passage without treating peace as a test you must pass. Consider one concern to name before God and one person you could ask for support.',
        'Hope' =>
          'There is room to read slowly and to bring sorrow into prayer. Notice what the passage says before asking it to answer every question. You may want to stay with one phrase, share the reading with someone you trust, or simply sit quietly before God.',
        'Relationships' =>
          'Read with a real relationship in mind, while allowing the passage to challenge your first response. What might patience, honesty, mercy, or a wise boundary look like here? Choose a response you can take responsibility for without trying to control another person.',
        'Wisdom' =>
          'Name one decision before you read. Look beyond a quick answer and consider the character, motives, and relationships addressed in the passage. You can take time to pray, seek trustworthy counsel, and decide on the next faithful step.',
        'Psalms' =>
          'Read this psalm once to hear it, then again to pray with it. Notice its images, changes of tone, and words addressed to God. You do not need to feel everything the writer feels. Which words help you speak honestly today?',
        _ =>
          'Faith takes shape in ordinary life. Read with attention to what this passage says about God and the response it invites. Rather than trying to change everything today, choose one concrete way to carry what you have read into your next conversation, task, or quiet moment.'
      };
  const ReadingPlan(
      this.id, this.title, this.topic, this.description, this.days);
}

List<PlanDay> days(String source) => source.split('|').map((s) {
      final parts = s.split('=');
      return PlanDay(parts[0], parts[1]);
    }).toList();
final readingPlans = <ReadingPlan>[
  ReadingPlan(
      'know-jesus',
      'Getting to Know Jesus',
      'Jesus',
      'Meet Jesus through His words, compassion, death, and resurrection.',
      days(
          'The Word among us=JHN.1.1-18|Come and see=JHN.1.35-51|Good news for the poor=LUK.4.14-21|Compassion for the crowd=MRK.6.30-44|The good shepherd=JHN.10.1-18|The cross=LUK.23.32-49|The risen Jesus=JHN.20.1-18')),
  ReadingPlan(
      'beginning',
      'Beginning Your Walk with God',
      'Faith',
      'Explore grace, faith, Scripture, prayer, and life in community.',
      days(
          'Saved by grace=EPH.2.1-10|A new beginning=JHN.3.1-21|Rooted in Scripture=2TI.3.10-17|Learn to pray=MAT.6.5-15|Life together=ACT.2.42-47|Walk by the Spirit=GAL.5.16-26|Keep looking to Jesus=HEB.12.1-3')),
  ReadingPlan(
      'prayer',
      'Learning to Pray',
      'Prayer',
      'Make room for honest conversation with God through seven biblical prayers and teachings.',
      days(
          'Our Father=MAT.6.5-15|Bring your requests=PHP.4.4-9|An honest lament=PSA.13.1-6|Give thanks=PSA.100.1-5|Ask with persistence=LUK.11.5-13|Pray for one another=EPH.3.14-21|Not my will=LUK.22.39-46')),
  ReadingPlan(
      'peace',
      'Finding Peace in Anxiety',
      'Peace',
      'Bring your concerns to God while reading passages about His care and presence.',
      days(
          'Attend to today=MAT.6.25-34|Bring every concern=PHP.4.4-9|God our refuge=PSA.46.1-11|Cast your cares=1PE.5.6-11|Rest for the weary=MAT.11.25-30|Peace in trouble=JHN.16.25-33|A shepherd beside you=PSA.23.1-6')),
  ReadingPlan(
      'trust',
      'Trusting God in Difficult Times',
      'Faith',
      'Read stories and prayers of trust without rushing past hardship.',
      days(
          'Trust with your whole heart=PRO.3.1-12|God in the valley=PSA.23.1-6|Faith in the storm=MRK.4.35-41|Honest questions=HAB.3.16-19|Treasure in fragile vessels=2CO.4.7-18|Love that holds us=ROM.8.31-39|Strength for today=ISA.40.27-31')),
  ReadingPlan(
      'forgiveness',
      'Forgiveness and a New Beginning',
      'Relationships',
      'Reflect on receiving mercy and extending forgiveness with wisdom.',
      days(
          'A father welcomes his son=LUK.15.11-32|Confession and mercy=PSA.32.1-11|Grace and truth=JHN.8.1-11|Forgive one another=COL.3.12-17|The unforgiving servant=MAT.18.21-35|Pursue peace=ROM.12.9-21|A clean heart=PSA.51.1-17')),
  ReadingPlan(
      'love',
      'Growing in Love',
      'Relationships',
      'Discover love expressed through service, patience, and practical care.',
      days(
          'God first loved us=1JN.4.7-21|Love is patient=1CO.13.1-13|Love your neighbor=LUK.10.25-37|Serve one another=JHN.13.1-17|Remain in love=JHN.15.1-17|Love your enemies=MAT.5.43-48|Love in action=1JN.3.16-24')),
  ReadingPlan(
      'wisdom',
      'Wisdom for Daily Decisions',
      'Wisdom',
      'Listen, seek counsel, and consider the character of a wise response.',
      days(
          'Ask for wisdom=JAS.1.2-8|Trust and guidance=PRO.3.1-12|Listen before speaking=JAS.1.19-27|Welcome good counsel=PRO.15.22-33|Wisdom from above=JAS.3.13-18|Count the cost=LUK.14.25-33|Build on the rock=MAT.7.24-29')),
  ReadingPlan(
      'gratitude',
      'Building a Grateful Heart',
      'Prayer',
      'Practice thanksgiving while making room for the realities of daily life.',
      days(
          'Enter with thanksgiving=PSA.100.1-5|Remember His goodness=PSA.103.1-14|One returns to give thanks=LUK.17.11-19|Contentment in every season=PHP.4.10-20|Thanks in community=COL.3.12-17|Receive daily bread=MAT.6.9-13|Rejoice and give thanks=1TH.5.12-24')),
  ReadingPlan(
      'grief',
      'Hope During Grief',
      'Hope',
      'Find space for lament, companionship, and hope. Move through these readings at your own pace.',
      days(
          'Jesus weeps=JHN.11.17-37|How long, Lord=PSA.13.1-6|Near to the brokenhearted=PSA.34.15-22|Comfort shared=2CO.1.3-11|Mercies each morning=LAM.3.19-33|Hope in resurrection=1TH.4.13-18|All things made new=REV.21.1-7')),
  ReadingPlan(
      'anger',
      'Overcoming Anger',
      'Relationships',
      'Reflect on anger, speech, self-control, and pursuing peace.',
      days(
          'Slow to anger=JAS.1.19-27|Do not let anger rule=EPH.4.25-32|A gentle answer=PRO.15.1-7|Seek reconciliation=MAT.5.21-26|Make room for peace=ROM.12.14-21|The fruit of the Spirit=GAL.5.16-26|Compassion and patience=COL.3.12-17')),
  ReadingPlan(
      'everyday-faith',
      'Faith in Everyday Life',
      'Faith',
      'Connect faith with work, words, generosity, and daily choices.',
      days(
          'Hear and do=JAS.1.19-27|Work wholeheartedly=COL.3.18-25|Speak with grace=COL.4.2-6|Serve with humility=PHP.2.1-11|Be faithful in small things=LUK.16.1-13|Practice generosity=2CO.9.6-15|Welcome the stranger=HEB.13.1-8|Do justice and love mercy=MIC.6.6-8|Care for those in need=JAS.2.14-26|Be salt and light=MAT.5.13-16|Carry each other=GAL.6.1-10|Offer your whole life=ROM.12.1-8|Endure with hope=HEB.12.1-3|Remain in Jesus=JHN.15.1-17')),
  ReadingPlan(
      'psalms',
      'Psalms for Everyday Life',
      'Psalms',
      'Pray with fourteen psalms across joy, doubt, gratitude, and hope.',
      days(
          'Rooted like a tree=PSA.1.1-6|Wonder at creation=PSA.8.1-9|Honest lament=PSA.13.1-6|God speaks=PSA.19.1-14|The shepherd=PSA.23.1-6|Light and salvation=PSA.27.1-14|Known and forgiven=PSA.32.1-11|Taste and see=PSA.34.1-22|Thirsting for God=PSA.42.1-11|Our refuge=PSA.46.1-11|A clean heart=PSA.51.1-17|A song of thanks=PSA.100.1-5|Search me and know me=PSA.139.1-24|Let everything praise=PSA.150.1-6')),
  ReadingPlan(
      'mark',
      'Walking Through Mark',
      'Jesus',
      'Read one chapter of Mark each day, following Jesus from Galilee to the empty tomb.',
      List.generate(
          16,
          (i) => PlanDay(
              [
                'The good news begins',
                'Authority and mercy',
                'A new family',
                'Seeds and storms',
                'Restoration and faith',
                'Bread in the wilderness',
                'The heart of the matter',
                'Who do you say I am',
                'Listen to Him',
                'The way of service',
                'The King enters Jerusalem',
                'Love God and neighbor',
                'Stay watchful',
                'Watch and pray',
                'The crucified King',
                'The empty tomb'
              ][i],
              'MRK.${i + 1}.1-${[
                45,
                28,
                35,
                41,
                43,
                56,
                37,
                38,
                50,
                52,
                33,
                44,
                37,
                72,
                47,
                20
              ][i]}'))),
  ReadingPlan(
      'follow-jesus',
      'Following Jesus Daily',
      'Jesus',
      'Spend thirty days listening to Jesus and considering one faithful response each day.',
      days(
          'Come and see=JHN.1.35-51|Follow Me=MRK.1.14-20|Blessed are the humble=MAT.5.1-12|Salt and light=MAT.5.13-16|Seek reconciliation=MAT.5.21-26|Love your enemies=MAT.5.43-48|Give quietly=MAT.6.1-4|Pray simply=MAT.6.5-15|Treasure that lasts=MAT.6.19-24|Seek first His kingdom=MAT.6.25-34|Examine your own heart=MAT.7.1-5|Ask and seek=MAT.7.7-12|Build on the rock=MAT.7.24-29|Receive His rest=MAT.11.25-30|Hear the Word=MRK.4.1-20|Trust in the storm=MRK.4.35-41|Compassion for the crowd=MRK.6.30-44|Take up your cross=MRK.8.27-38|Welcome the child=MRK.9.33-37|Serve rather than rule=MRK.10.35-45|Love your neighbor=LUK.10.25-37|Sit and listen=LUK.10.38-42|Return to the Father=LUK.15.11-32|Give thanks=LUK.17.11-19|Wash one another’s feet=JHN.13.1-17|Love one another=JHN.13.31-35|Remain in the vine=JHN.15.1-17|Pray in surrender=LUK.22.39-46|Hope in the risen Lord=JHN.20.1-18|Go and make disciples=MAT.28.16-20')),
];
