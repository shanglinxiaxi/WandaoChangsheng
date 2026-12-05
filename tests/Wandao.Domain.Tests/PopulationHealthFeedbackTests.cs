using Wandao.Domain;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class PopulationHealthFeedbackTests
{
    private static IntegratedWorldState State(
        int disease = 50, int sanitation = 80, int grain = 100, int population = 10,
        bool infirmary = false, int medicine = 0) => new(
        new SocietyState(10,
            medicine > 0
                ? [new Person("doctor", "医者", SocietyRole.Official, "river",
                    Skills: new Dictionary<SocietySkill, int>
                    {
                        [SocietySkill.Medicine] = medicine,
                        [SocietySkill.PublicHealth] = medicine
                    })]
                : [],
            [new Household("home", "river", Population: population, Grain: grain,
                ChildCount: 2, AdultCount: population - 2)],
            [new Region("river", "河谷")], [], [], WeatherSeed: 3),
        Buildings: infirmary
            ? [new Building("infirmary", "river", BuildingType.Infirmary, Condition: 90)]
            : [],
        Health: [new HealthRecord("home", disease, sanitation, 60)]);

    [Fact]
    public void Daily_health_uses_nutrition_sanitation_weather_and_medicine_feedback()
    {
        var untreated = new PopulationDailyPhase().Execute(State(),
            new WorldTickContext("health-untreated", new WorldDay(11), 0));
        var treated = new PopulationDailyPhase().Execute(State(infirmary: true, medicine: 6),
            new WorldTickContext("health-treated", new WorldDay(11), 0));

        var untreatedHealth = untreated.HealthItems.Single();
        var treatedHealth = treated.HealthItems.Single();
        Assert.Equal(11, untreatedHealth.LastUpdatedDay);
        Assert.Equal(11, treatedHealth.LastUpdatedDay);
        Assert.True(treatedHealth.DiseaseBurden < untreatedHealth.DiseaseBurden);
        Assert.True(treatedHealth.Sanitation >= untreatedHealth.Sanitation);
        Assert.Equal(100, untreatedHealth.Nutrition);
    }

    [Fact]
    public void Severe_disease_causes_population_loss_and_updates_age_cohorts()
    {
        var initial = State(disease: 100, sanitation: 0, grain: 100, population: 10);
        var next = new PopulationDailyPhase().Execute(initial,
            new WorldTickContext("disease-mortality", new WorldDay(11), 0));
        var home = next.Society.Households.Single();

        Assert.True(home.Population < 10);
        Assert.Equal(home.Population, home.ChildCount + home.AdultCount + home.ElderCount);
        Assert.Equal(100, next.HealthItems.Single().DiseaseBurden);
        Assert.Equal(10, initial.Society.Households.Single().Population);
    }

    [Fact]
    public void Seasonal_outbreak_is_seeded_recorded_and_persisted_as_a_world_event()
    {
        var initial = State(disease: 50, sanitation: 0) with
        {
            Society = State(disease: 50, sanitation: 0).Society with { Day = 179 }
        };
        var proposal = new PopulationDailyPhase().Propose(initial,
            new WorldTickContext("outbreak-day-180", new WorldDay(180), 0));
        var next = proposal.Apply(initial);

        Assert.Contains(proposal.Events, item => item.EventType == "health_outbreak_detected");
        Assert.Contains(next.EventItems, item => item.Type == "health_outbreak_detected");
        Assert.Equal(180, next.HealthItems.Single().LastOutbreakDay);
    }

    [Fact]
    public void Household_famine_and_disease_deaths_update_individual_profiles_and_person_status()
    {
        var initial = State(disease: 100, sanitation: 0, grain: 100, population: 10) with
        {
            Society = State(disease: 100, sanitation: 0, grain: 100, population: 10).Society with
            {
                People = [new Person("resident", "居民", SocietyRole.Farmer, "river", "home")]
            }
        };

        var next = new PopulationDailyPhase().Execute(initial,
            new WorldTickContext("individual-mortality", new WorldDay(11), 0));

        Assert.Equal(10, next.Society.People.Count);
        Assert.Single(next.Society.People, person => !person.Active);
        var profile = Assert.Single(next.PersonProfileItems, item => item.DeathDay == 11);
        Assert.Equal("疾病", profile.DeathCause);
        Assert.Contains(next.EventItems, item => item.Type == "person_died");
        Assert.Empty(initial.PersonProfileItems);
        Assert.True(initial.Society.People.Single().Active);
    }

    [Fact]
    public void Kernel_commits_health_feedback_with_population_and_calendar_in_one_revision()
    {
        var kernel = new IntegratedWorldKernel(State(disease: 70, sanitation: 30));

        var result = kernel.RunWorldTick("health-kernel-day-11", 0, new WorldDay(11));

        Assert.True(result.Committed, result.RejectionReason);
        Assert.Equal(11, kernel.State.Society.Day);
        Assert.Equal(11, kernel.State.HealthItems.Single().LastUpdatedDay);
        Assert.Equal(1, kernel.Revision);
        Assert.Contains(kernel.EventLog, item => item.EventType == "population_settled");
    }
}
